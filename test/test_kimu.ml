open Kimu

let failures = ref 0

let check name cond =
  if not cond then begin
    incr failures;
    Printf.printf "FAIL  %s\n" name
  end

let check_eq name ~expected ~actual =
  check (Printf.sprintf "%s (expected %d, got %d)" name expected actual)
    (expected = actual)

(* A glyph whose rows disagree on width shears every letter after it in the
   banner, so this is checked exhaustively rather than by sampling. *)
let test_font () =
  List.iter
    (fun (c, rows) ->
      check_eq
        (Printf.sprintf "glyph '%c' height" c)
        ~expected:Art.glyph_height ~actual:(Array.length rows);
      let w = Text.width rows.(0) in
      Array.iteri
        (fun i r ->
          check_eq
            (Printf.sprintf "glyph '%c' row %d width" c i)
            ~expected:w ~actual:(Text.width r))
        rows)
    Art.font

(* Likewise the weather glyphs: the text column beside them must not move when
   the forecast changes. *)
let test_sky_art () =
  let skies =
    [
      ("clear", Art.Clear);
      ("partly", Art.PartlyCloudy);
      ("cloudy", Art.Cloudy);
      ("fog", Art.Fog);
      ("drizzle", Art.Drizzle);
      ("rain", Art.Rain);
      ("snow", Art.Snow);
      ("thunder", Art.Thunder);
      ("unknown", Art.Unknown);
    ]
  in
  List.iter
    (fun (name, sky) ->
      List.iter
        (fun day ->
          let rows = Art.sky_art ~day sky in
          check_eq
            (Printf.sprintf "sky %s day=%b rows" name day)
            ~expected:5 ~actual:(List.length rows);
          List.iteri
            (fun i r ->
              check_eq
                (Printf.sprintf "sky %s day=%b row %d width" name day i)
                ~expected:Art.sky_art_width ~actual:(Text.width r))
            rows;
          (* The colour mask is walked alongside the art one character at a
             time, so a mask that is a character short would silently leave the
             tail of a row uncoloured. *)
          let mask = Art.sky_mask ~day sky in
          check_eq
            (Printf.sprintf "sky %s day=%b mask row count" name day)
            ~expected:(List.length rows) ~actual:(List.length mask);
          List.iteri
            (fun i m ->
              check_eq
                (Printf.sprintf "sky %s day=%b mask row %d length" name day i)
                ~expected:Art.sky_art_width ~actual:(String.length m))
            mask;
          (* Painting must not change how wide the art renders. *)
          Ansi.set_mode Ansi.Truecolor;
          List.iteri
            (fun i r ->
              check_eq
                (Printf.sprintf "sky %s day=%b painted row %d width" name day i)
                ~expected:Art.sky_art_width ~actual:(Text.width r))
            (Art.sky_art_painted Theme.default ~day sky))
        [ true; false ])
    skies

let test_banner () =
  let rows = Art.banner "KIMU" in
  check_eq "banner row count" ~expected:Art.glyph_height
    ~actual:(List.length rows);
  let w = Text.width (List.hd rows) in
  List.iteri
    (fun i r ->
      check_eq (Printf.sprintf "banner row %d width" i) ~expected:w
        ~actual:(Text.width r))
    rows;
  check "banner of empty string is empty" (Art.banner "" = []);
  (* The gradient adds escapes; it must not add columns. *)
  Ansi.set_mode Ansi.Truecolor;
  List.iter2
    (fun plain painted ->
      check_eq "painted banner row keeps its width" ~expected:(Text.width plain)
        ~actual:(Text.width painted))
    rows
    (Art.banner_painted Theme.default "KIMU");
  check "a painted banner actually carries colour"
    (List.exists (fun r -> String.contains r '\027') (Art.banner_painted Theme.default "KIMU"));
  Ansi.set_mode Ansi.Mono;
  check "mono mode leaves the banner unpainted"
    (Art.banner_painted Theme.default "KIMU" = rows);
  Ansi.set_mode Ansi.Truecolor;
  (* Unsupported characters fall back to a blank rather than vanishing. *)
  check_eq "banner width is stable for unknown chars"
    ~expected:(Art.banner_width "  ")
    ~actual:(Art.banner_width "~~")

(* Notes round-trip through a real file in a scratch config dir, since the
   store is the contract between `kimu note add` and a running dashboard. *)
let test_notes () =
  let dir = Filename.concat (Filename.get_temp_dir_name ()) "kimu-test-notes" in
  Unix.putenv "KIMU_CONFIG_DIR" dir;
  (try Sys.remove (Paths.notes_file ()) with _ -> ());
  check "empty store loads as empty" (Notes.load () = []);
  let notes = Notes.add "first" in
  check_eq "one note after add" ~expected:1 ~actual:(List.length notes);
  let notes = Notes.add "second" in
  check_eq "two notes after second add" ~expected:2 ~actual:(List.length notes);
  check "ids are distinct"
    (match notes with [ a; b ] -> a.Notes.id <> b.Notes.id | _ -> false);
  check "reload sees both"
    (List.map (fun n -> n.Notes.text) (Notes.load ()) = [ "first"; "second" ]);
  check "blank text is ignored" (List.length (Notes.add "   ") = 2);
  let id = (List.hd notes).Notes.id in
  check "remove reports success" (Notes.remove id <> None);
  check "removing an unknown id reports failure" (Notes.remove 9999 = None);
  check "survivor is the second note"
    (List.map (fun n -> n.Notes.text) (Notes.load ()) = [ "second" ]);
  (* An id is never reused, so a stale reference cannot delete a new note. *)
  let notes = Notes.add "third" in
  check "ids keep climbing after removal"
    (List.for_all (fun n -> n.Notes.id <> id) notes);
  Notes.clear ();
  check_eq "clear empties the store" ~expected:0 ~actual:(Notes.count ());
  (* A corrupt store degrades to empty rather than raising. *)
  Paths.write_atomic (Paths.notes_file ()) "{ this is not json";
  check "corrupt store loads as empty" (Notes.load () = []);
  (try Sys.remove (Paths.notes_file ()) with _ -> ())

(* A config that sets one key must keep the defaults for every other key, and
   a bad value must not take the rest of the file down with it. *)
let test_config () =
  let dir = Filename.concat (Filename.get_temp_dir_name ()) "kimu-test-config" in
  Unix.putenv "KIMU_CONFIG_DIR" dir;
  let write s = Paths.write_atomic (Paths.config_file ()) s in
  (try Sys.remove (Paths.config_file ()) with _ -> ());
  let c, warn = Config.load () in
  check "missing config yields defaults" (c = Config.default);
  check "missing config is not a warning" (warn = None);

  write {|{"location": "Oslo"}|};
  let c, _ = Config.load () in
  check "location is read" (c.Config.place = Some "Oslo");
  check "unset banner keeps its default" (c.Config.banner = Config.default.banner);
  check "unset theme keeps its default"
    (c.Config.theme.Theme.name = Config.default.theme.Theme.name);

  write {|{"units": "fahrenheit", "theme": "nord", "show_seconds": true}|};
  let c, _ = Config.load () in
  check "units parse" (c.Config.units = Weather.Fahrenheit);
  check "theme resolves by name" (c.Config.theme.Theme.name = "nord");
  check "booleans parse" (c.Config.show_seconds = true);

  write {|{"theme": "not-a-theme"}|};
  let c, _ = Config.load () in
  check "unknown theme falls back to the default"
    (c.Config.theme.Theme.name = Config.default.theme.Theme.name);

  (* A zero interval would spin the refresh thread; a one-second weather poll
     would get the user rate-limited. Both are clamped, not honoured. *)
  write {|{"system_refresh_seconds": 0, "weather_refresh_seconds": 1}|};
  let c, _ = Config.load () in
  check "system refresh is clamped above zero" (c.Config.system_refresh >= 0.5);
  check "weather refresh is clamped to a polite floor"
    (c.Config.weather_refresh >= 60.);

  write "{ not json at all";
  let c, warn = Config.load () in
  check "malformed config still yields defaults" (c = Config.default);
  check "malformed config warns" (warn <> None);

  (* Round-trip: what write emits, load must read back unchanged. *)
  let original =
    {
      Config.default with
      Config.banner = "hello";
      Config.place = Some "Kyoto";
      Config.units = Weather.Fahrenheit;
      Config.theme = List.nth Theme.all 2;
      Config.show_seconds = true;
    }
  in
  Config.write original;
  let c, _ = Config.load () in
  check "config round-trips through write/load" (c = original);
  (try Sys.remove (Paths.config_file ()) with _ -> ())

(* Width measurement is the foundation the whole layout stands on: it has to
   count display columns, not bytes, and skip escape sequences entirely. *)
let test_text () =
  check_eq "ascii width" ~expected:5 ~actual:(Text.width "hello");
  check_eq "accented latin is one column each" ~expected:4
    ~actual:(Text.width "café");
  check_eq "degree sign is one column" ~expected:4 ~actual:(Text.width "28°C");
  check_eq "CJK is two columns each" ~expected:6 ~actual:(Text.width "日本語");
  check_eq "box drawing is one column" ~expected:3 ~actual:(Text.width "╭─╮");
  check_eq "SGR escapes are not content" ~expected:5
    ~actual:(Text.width "\027[38;2;1;2;3mhello\027[0m");
  check_eq "an escape alone is zero columns" ~expected:0
    ~actual:(Text.width "\027[0m");

  check_eq "fit pads short input" ~expected:10 ~actual:(Text.width (Text.fit 10 "abc"));
  check_eq "fit cuts long input" ~expected:3 ~actual:(Text.width (Text.fit 3 "abcdefg"));
  check_eq "fit is exact around wide chars" ~expected:5
    ~actual:(Text.width (Text.fit 5 "日本語"));
  check_eq "fit keeps styled text to its budget" ~expected:6
    ~actual:(Text.width (Text.fit 6 "\027[1mabcdefghij\027[0m"));
  check "truncating styled text closes the style"
    (let cut = Text.truncate 3 "\027[1mabcdefghij\027[0m" in
     String.length cut > 3 && Text.width cut = 3);
  check_eq "ellipsis is counted in the budget" ~expected:5
    ~actual:(Text.width (Text.truncate ~ellipsis:"…" 5 "abcdefghij"));
  check "short input is returned untouched" (Text.truncate 20 "abc" = "abc");
  check_eq "pad_left reaches the width" ~expected:8
    ~actual:(Text.width (Text.pad_left 8 "42%"));
  check_eq "center reaches the width" ~expected:9
    ~actual:(Text.width (Text.center 9 "abc"));
  (* A word longer than the wrap width must break rather than overflow. *)
  check "wrap never exceeds its width"
    (List.for_all (fun l -> Text.width l <= 10) (Text.wrap 10 "a supercalifragilistic word here"))

let test_blocks () =
  let t = Theme.default in
  (* Whatever the ratio, a gauge occupies exactly the width asked for. *)
  List.iter
    (fun r ->
      List.iter
        (fun w ->
          check_eq
            (Printf.sprintf "gauge w=%d r=%.2f" w r)
            ~expected:w
            ~actual:(Text.width (Block.gauge ~theme:t ~width:w ~color:t.Theme.good r)))
        [ 1; 4; 10; 17; 40 ])
    [ 0.; 0.001; 0.126; 0.5; 0.999; 1.; 1.5; -0.3 ];
  (* Without colour, fill and track have to differ by character or the bar is
     an undifferentiated row of blocks. *)
  Ansi.set_mode Ansi.Mono;
  let bar = Block.gauge ~theme:t ~width:10 ~color:t.Theme.good 0.5 in
  check "mono gauge emits no escapes" (not (String.contains bar '\027'));
  check "mono gauge distinguishes fill from track"
    (String.length bar > 0
    && (match Text.chars bar with
       | first :: _ -> first = "█" && List.exists (fun c -> c = "░") (Text.chars bar)
       | [] -> false));
  check_eq "mono gauge is still exactly the requested width" ~expected:10
    ~actual:(Text.width bar);
  Ansi.set_mode Ansi.Truecolor;
  let p = Block.panel ~theme:t ~title:"hi" ~footer:"3 notes" ~width:30 [ "a"; "b" ] in
  check "panel reports the width it was given" (p.Block.width = 30);
  check "every panel line is exactly that wide"
    (List.for_all (fun l -> Text.width l = 30) p.Block.lines);
  check_eq "panel is content plus two borders" ~expected:4 ~actual:(Block.height p);
  (* Side-by-side blocks of unequal height pad to the tallest. *)
  let a = Block.make 10 [ "one" ] and b = Block.make 5 [ "x"; "y"; "z" ] in
  let h = Block.hcat ~gap:2 [ a; b ] in
  check_eq "hcat width sums with gaps" ~expected:17 ~actual:h.Block.width;
  check_eq "hcat height is the tallest" ~expected:3 ~actual:(Block.height h);
  check "hcat lines are all full width"
    (List.for_all (fun l -> Text.width l = 17) h.Block.lines);
  let v = Block.vcat [ a; b ] in
  check_eq "vcat width is the widest" ~expected:10 ~actual:v.Block.width;
  check "vcat lines are all full width"
    (List.for_all (fun l -> Text.width l = 10) v.Block.lines)

let test_weather_codes () =
  (* Every documented WMO code must map to real art and real prose; an
     unmapped one would silently render as "unknown" in the panel. *)
  let documented =
    [ 0; 1; 2; 3; 45; 48; 51; 53; 55; 56; 57; 61; 63; 65; 66; 67; 71; 73; 75;
      77; 80; 81; 82; 85; 86; 95; 96; 99 ]
  in
  List.iter
    (fun c ->
      check (Printf.sprintf "code %d has a description" c) (Weather.describe c <> "unknown");
      check (Printf.sprintf "code %d has art" c) (Weather.sky_of_code c <> Art.Unknown))
    documented;
  check "an undocumented code degrades to unknown"
    (Weather.sky_of_code 12345 = Art.Unknown);
  check "celsius parses" (Weather.units_of_string "C" = Weather.Celsius);
  check "fahrenheit parses" (Weather.units_of_string "Fahrenheit" = Weather.Fahrenheit);
  check "an unrecognised unit falls back to celsius"
    (Weather.units_of_string "kelvin" = Weather.Celsius)

let test_pretty () =
  check "bytes scales to G" (Pretty.bytes 12_884_901_888L = "12G");
  check "bytes keeps a decimal when small" (Pretty.bytes 1_610_612_736L = "1.5G");
  check "bytes handles plain byte counts" (Pretty.bytes 512L = "512B");
  check "duration prefers days" (Pretty.duration 2_241_163 = "25d 22h");
  check "duration falls to hours" (Pretty.duration 11_640 = "3h 14m");
  check "duration falls to minutes" (Pretty.duration 300 = "5m");
  check "percent rounds" (Pretty.percent 0.766 = "77%");
  let now = 1_000_000. in
  check "ago: seconds" (Pretty.ago ~now (now -. 30.) = "now");
  check "ago: minutes" (Pretty.ago ~now (now -. 300.) = "5m");
  check "ago: hours" (Pretty.ago ~now (now -. 7200.) = "2h");
  check "ago: days" (Pretty.ago ~now (now -. 200_000.) = "2d")

(* The layout regression guard: for any terminal width, in any data state, in
   either colour mode, every line of the frame must be exactly the frame width.
   A drift of one column here is a visibly broken border. *)
let test_dashboard_layout () =
  let sys =
    {
      Sysinfo.host = "testbox";
      os = "TestOS 1.0";
      uptime = 2_241_163;
      load = (3.32, 2.89, 2.48);
      cpu = Some { Sysinfo.usage = 0.42; cores = 10; model = "Test CPU" };
      mem = Some { Sysinfo.used = 12_884_901_888L; total = 17_179_869_184L };
      disk = Some { Sysinfo.used = 210_000_000_000L; total = 214_000_000_000L; mount = "/" };
      battery = Some { Sysinfo.percent = 15; charging = true; plugged = true };
    }
  in
  let weather =
    {
      Weather.location = { Weather.name = "Bengaluru"; region = "Karnataka"; lat = 12.9; lon = 77.5 };
      temp = 28.4;
      feels_like = 30.1;
      humidity = 59;
      wind = 24.6;
      code = 2;
      is_day = true;
      high = 31.2;
      low = 21.4;
      units = Weather.Celsius;
    }
  in
  let notes =
    [
      { Notes.id = 1; text = "short"; created = 0. };
      { Notes.id = 2; text = String.make 200 'x'; created = 0. };
      { Notes.id = 3; text = "日本語のノート wide characters"; created = 0. };
    ]
  in
  let base =
    {
      Dashboard.config = Config.default;
      sys = Some sys;
      weather = Some (Ok weather);
      notes;
      now = 1_000_000.;
      status = None;
    }
  in
  (* Loading, failed, empty and no-battery states all have to lay out too. *)
  let variants =
    [
      ("full", base);
      ("loading", { base with Dashboard.sys = None; weather = None });
      ("weather error", { base with Dashboard.weather = Some (Error "network is unreachable right now") });
      ("no notes", { base with Dashboard.notes = [] });
      ("no battery", { base with Dashboard.sys = Some { sys with Sysinfo.battery = None } });
      ("no metrics", { base with Dashboard.sys = Some { sys with Sysinfo.cpu = None; mem = None; disk = None; battery = None } });
      ("status", { base with Dashboard.status = Some "refreshing…" });
    ]
  in
  List.iter
    (fun mode ->
      Ansi.set_mode mode;
      List.iter
        (fun (name, state) ->
          List.iter
            (fun w ->
              let frame = Dashboard.render ~width:w ~height:40 state in
              List.iteri
                (fun i line ->
                  check_eq
                    (Printf.sprintf "%s w=%d line %d" name w i)
                    ~expected:frame.Block.width ~actual:(Text.width line))
                frame.Block.lines;
              (* --no-color and a redirected pipe must produce output with no
                 escape sequences at all, not merely colourless ones. *)
              if mode = Ansi.Mono then
                check
                  (Printf.sprintf "%s w=%d is free of escapes in mono" name w)
                  (List.for_all (fun l -> not (String.contains l '\027')) frame.Block.lines);
              check
                (Printf.sprintf "%s w=%d frame is at least as wide as asked" name w)
                (frame.Block.width >= min w 24))
            [ 24; 30; 40; 55; 64; 73; 74; 85; 86; 87; 100; 120; 200 ])
        variants)
    [ Ansi.Truecolor; Ansi.Ansi256; Ansi.Mono ];
  (* A short terminal must drop the block banner rather than overflow. *)
  let tall = Dashboard.render ~width:100 ~height:40 base in
  let short = Dashboard.render ~width:100 ~height:12 base in
  check "a short terminal renders a shorter frame"
    (Block.height short < Block.height tall);
  Ansi.set_mode Ansi.Truecolor

let () =
  test_font ();
  test_sky_art ();
  test_banner ();
  test_text ();
  test_blocks ();
  test_weather_codes ();
  test_pretty ();
  test_dashboard_layout ();
  test_notes ();
  test_config ();
  if !failures > 0 then begin
    Printf.printf "\n%d check(s) failed\n" !failures;
    exit 1
  end
  else print_endline "all checks passed"
