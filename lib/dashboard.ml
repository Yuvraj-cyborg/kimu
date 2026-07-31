(* Composing the homepage.

   The dashboard is a pure function of a snapshot: given the collected data and
   the terminal size it returns the frame. Nothing here does I/O, which keeps
   the layout testable and lets the TUI redraw from a cached state while
   refreshes happen on other threads. *)

type state = {
  config : Config.t;
  sys : Sysinfo.t option;  (** None until the first sample lands *)
  weather : (Weather.t, string) result option;  (** None while fetching *)
  notes : Notes.note list;
  now : float;
  status : string option;  (** transient message, e.g. "refreshing" *)
}

let panel_rows = 5

(* Minimum useful widths. Below the sum of these the columns stack instead of
   shrinking into unreadability. *)
let min_weather = 32
let min_system = 30
let min_inbox = 22
let gap = 1

(* Hand out surplus columns in proportion to how much each panel benefits from
   them, giving any rounding remainder to the last column so the row always
   fills the terminal exactly. *)
let split_widths total mins weights =
  let n = List.length mins in
  let avail = total - (gap * (n - 1)) in
  let base = List.fold_left ( + ) 0 mins in
  let extra = max 0 (avail - base) in
  let tw = List.fold_left ( + ) 0 weights in
  let given = ref 0 in
  List.mapi
    (fun i (m, w) ->
      if i = n - 1 then m + (extra - !given)
      else begin
        let share = extra * w / tw in
        given := !given + share;
        m + share
      end)
    (List.combine mins weights)

(* ---------- header ---------- *)

let header ~(theme : Theme.t) ~(config : Config.t) ~width ~compact state =
  let tm = Unix.localtime state.now in
  let clock =
    if config.Config.show_seconds then Pretty.clock_secs tm else Pretty.clock tm
  in
  let who = match config.Config.name with Some n -> ", " ^ n | None -> "" in
  let subtitle =
    String.concat
      (Ansi.style ~fg:theme.muted " · ")
      [
        Ansi.style ~fg:theme.text (Pretty.greeting tm ^ who);
        Ansi.style ~fg:theme.muted (Pretty.date_line tm);
        Ansi.style ~fg:theme.accent ~bold:true clock;
      ]
  in
  let banner = Art.banner config.Config.banner in
  let fits =
    (not compact) && banner <> [] && Text.width (List.hd banner) <= width
  in
  if fits then
    Block.make width
      ((List.map
          (fun row -> Text.center width (Ansi.style ~fg:theme.accent ~bold:true row))
          banner)
      @ [ ""; Text.center width subtitle ])
  else
    (* Not enough room for block letters: fall back to a single styled line so
       the header still identifies the screen. *)
    let title = Ansi.style ~fg:theme.accent ~bold:true (String.uppercase_ascii config.Config.banner) in
    Block.make width [ Text.center width title; Text.center width subtitle ]

(* ---------- weather ---------- *)

let weather_lines ~(theme : Theme.t) ~text_width (w : Weather.t) =
  let m s = Ansi.style ~fg:theme.muted s in
  [
    Ansi.style ~fg:theme.accent ~bold:true (Weather.temp_string w w.Weather.temp);
    Ansi.style ~fg:theme.text (Weather.summary w);
    m (Printf.sprintf "feels %s" (Weather.temp_string w w.Weather.feels_like));
    m
      (Printf.sprintf "hi %s lo %s"
         (Weather.temp_deg w w.Weather.high)
         (Weather.temp_deg w w.Weather.low));
    m
      (Printf.sprintf "%d%% · %.0f%s" w.Weather.humidity w.Weather.wind
         (Weather.wind_unit w.Weather.units));
  ]
  |> List.map (Text.fit text_width)

let weather_panel ~(theme : Theme.t) ~width state =
  let inner = width - 4 in
  let text_width = max 1 (inner - Art.sky_art_width - 2) in
  let sky, day, body, footer =
    match state.weather with
    | Some (Ok w) ->
        ( Weather.sky w,
          w.Weather.is_day,
          weather_lines ~theme ~text_width w,
          Some (Weather.label w.Weather.location) )
    | Some (Error e) ->
        ( Art.Unknown,
          true,
          List.map (Text.fit text_width)
            (Ansi.style ~fg:theme.crit "unavailable"
            :: List.map (Ansi.style ~fg:theme.muted) (Text.wrap text_width e)),
          None )
    | None ->
        ( Art.Unknown,
          true,
          [ Ansi.style ~fg:theme.muted "fetching…" ],
          None )
  in
  let art = Art.sky_art ~day sky in
  let color = Art.sky_color theme ~day sky in
  let rows =
    List.init panel_rows (fun i ->
        let a = match List.nth_opt art i with Some a -> a | None -> Text.spaces Art.sky_art_width in
        let t = match List.nth_opt body i with Some t -> t | None -> "" in
        Ansi.style ~fg:color a ^ "  " ^ t)
  in
  Block.panel ~theme ~title:"weather" ?footer ~width rows

(* ---------- system ---------- *)

let gauge_row ~(theme : Theme.t) ~width ~label ~value ~color ratio =
  let bar_width = max 4 (width - 4 - 1 - 5) in
  Printf.sprintf "%s %s %s"
    (Ansi.style ~fg:theme.muted (Text.fit 3 label))
    (Block.gauge ~theme ~width:bar_width ~color ratio)
    (Ansi.style ~fg:theme.text (Text.pad_left 5 value))

let system_panel ~(theme : Theme.t) ~width state =
  let inner = width - 4 in
  let m s = Ansi.style ~fg:theme.muted s in
  match state.sys with
  | None ->
      Block.panel ~theme ~title:"system" ~width
        (m "sampling…" :: List.init (panel_rows - 1) (fun _ -> ""))
  | Some s ->
      let rows = ref [] in
      let add r = rows := r :: !rows in
      let gauge label value color ratio =
        add (gauge_row ~theme ~width:inner ~label ~value ~color ratio)
      in
      (match s.Sysinfo.cpu with
      | Some c ->
          gauge "cpu" (Pretty.percent c.Sysinfo.usage) (Theme.level theme c.Sysinfo.usage)
            c.Sysinfo.usage
      | None -> add (m "cpu   n/a"));
      (match s.Sysinfo.mem with
      | Some mm ->
          let r = Sysinfo.ratio mm.Sysinfo.used mm.Sysinfo.total in
          gauge "mem" (Pretty.percent r) (Theme.level theme r) r
      | None -> add (m "mem   n/a"));
      (match s.Sysinfo.disk with
      | Some d ->
          let r = Sysinfo.ratio d.Sysinfo.used d.Sysinfo.total in
          gauge "dsk" (Pretty.percent r) (Theme.level theme r) r
      | None -> add (m "dsk   n/a"));
      (match s.Sysinfo.battery with
      | Some b ->
          let r = float_of_int b.Sysinfo.percent /. 100. in
          (* Battery reads the other way round: empty is the bad end, so the
             threshold colour is picked on the inverse ratio. A charging pack
             is never alarming, however low it is. *)
          let color =
            if b.Sysinfo.charging || b.Sysinfo.plugged then theme.good
            else Theme.level theme (1. -. r)
          in
          let mark = if b.Sysinfo.charging then "+" else if b.Sysinfo.plugged then "=" else "" in
          gauge "bat" (Printf.sprintf "%d%%%s" b.Sysinfo.percent mark) color r
      | None -> (* desktop or VM: leave the row to the padding below *) ());
      let l1, l5, l15 = s.Sysinfo.load in
      add (m (Text.fit inner (Printf.sprintf "load %.2f %.2f %.2f" l1 l5 l15)));
      let rows = List.rev !rows in
      let rows =
        List.init panel_rows (fun i ->
            match List.nth_opt rows i with Some r -> r | None -> "")
      in
      Block.panel ~theme ~title:"system" ~footer:("up " ^ Pretty.duration s.Sysinfo.uptime) ~width rows

(* ---------- inbox ---------- *)

let inbox_panel ~(theme : Theme.t) ~width state =
  let inner = width - 4 in
  let m s = Ansi.style ~fg:theme.muted s in
  let n = List.length state.notes in
  let rows =
    if n = 0 then
      [ m "nothing pinned"; ""; m "add one with"; m "kimu note add \"…\"" ]
    else
      (* Newest first, so a note added moments ago is the one you see. *)
      List.rev state.notes
      |> List.filteri (fun i _ -> i < panel_rows)
      |> List.map (fun (note : Notes.note) ->
             let age = Pretty.ago ~now:state.now note.Notes.created in
             let id = Printf.sprintf "%d" note.Notes.id in
             let text_width = max 1 (inner - Text.width id - Text.width age - 2) in
             Printf.sprintf "%s %s %s"
               (m id)
               (Ansi.style ~fg:theme.text
                  (Text.fit ~ellipsis:"…" text_width note.Notes.text))
               (m age))
  in
  let rows =
    List.init panel_rows (fun i -> match List.nth_opt rows i with Some r -> r | None -> "")
  in
  let footer =
    if n = 0 then None
    else Some (Printf.sprintf "%d note%s" n (if n = 1 then "" else "s"))
  in
  Block.panel ~theme ~title:"inbox" ?footer ~width rows

(* ---------- frame ---------- *)

let keyhint ~(theme : Theme.t) ~width state =
  let m s = Ansi.style ~fg:theme.muted s in
  let k s = Ansi.style ~fg:theme.title s in
  let hint =
    String.concat (m "   ")
      [ k "q" ^ m " quit"; k "r" ^ m " refresh"; k "t" ^ m " theme" ]
  in
  let line =
    match state.status with
    | Some s -> Ansi.style ~fg:theme.accent_alt s
    | None -> hint
  in
  Block.make width [ Text.center width line ]

(* Three columns when there is room, two plus a full-width inbox when there is
   not, and a single stack on a narrow terminal. *)
let panels ~theme ~width state =
  let three = min_weather + min_system + min_inbox + (2 * gap) in
  let two = min_weather + min_system + gap in
  if width >= three then
    let ws = split_widths width [ min_weather; min_system; min_inbox ] [ 2; 3; 3 ] in
    match ws with
    | [ a; b; c ] ->
        Block.hcat ~gap
          [
            weather_panel ~theme ~width:a state;
            system_panel ~theme ~width:b state;
            inbox_panel ~theme ~width:c state;
          ]
    | _ -> Block.blank width 0
  else if width >= two then
    let ws = split_widths width [ min_weather; min_system ] [ 1; 1 ] in
    match ws with
    | [ a; b ] ->
        Block.vcat ~gap:0
          [
            Block.hcat ~gap
              [ weather_panel ~theme ~width:a state; system_panel ~theme ~width:b state ];
            inbox_panel ~theme ~width state;
          ]
    | _ -> Block.blank width 0
  else
    Block.vcat
      [
        weather_panel ~theme ~width state;
        system_panel ~theme ~width state;
        inbox_panel ~theme ~width state;
      ]

let render ~width ~height state =
  let theme = state.config.Config.theme in
  let width = max 24 width in
  let body = panels ~theme ~width state in
  (* Reserve room for the header's blank line and the key hints; if the banner
     will not fit in what is left, the header collapses to one line. *)
  let compact = height < Art.glyph_height + Block.height body + 5 in
  let head = header ~theme ~config:state.config ~width ~compact state in
  Block.vcat ~gap:1 [ head; body; keyhint ~theme ~width state ]

let to_string ~width ~height state = Block.render (render ~width ~height state)
