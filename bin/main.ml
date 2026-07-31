(* Command line entry point.

   The bare `kimu` opens the live dashboard; everything else is a subcommand
   for managing the state the dashboard reads. Flags override the config file
   for a single run without writing to it. *)

open Kimu
open Cmdliner

let version = "0.1.0"

let warn msg = prerr_endline ("kimu: " ^ msg)

(* Load the config, then layer any flags on top. A flag that was not passed
   leaves the configured value alone. *)
let effective ?place ?units ?theme ?banner ~no_color () =
  let cfg, problem = Config.load () in
  Option.iter warn problem;
  if no_color then Ansi.force Ansi.Mono;
  let cfg = match place with Some p -> { cfg with Config.place = Some p } | None -> cfg in
  let cfg =
    match units with
    | Some u -> { cfg with Config.units = Weather.units_of_string u }
    | None -> cfg
  in
  let cfg = match banner with Some b -> { cfg with Config.banner = b } | None -> cfg in
  let cfg =
    match theme with
    | None -> cfg
    | Some t -> (
        match Theme.find t with
        | Some t -> { cfg with Config.theme = t }
        | None ->
            warn
              (Printf.sprintf "unknown theme %S, using %s (available: %s)" t
                 cfg.Config.theme.Theme.name
                 (String.concat ", " Theme.names));
            cfg)
  in
  cfg

(* ---------- shared flags ---------- *)

let place_arg =
  Arg.(
    value
    & opt (some string) None
    & info [ "p"; "place" ] ~docv:"PLACE"
        ~doc:"Weather location, e.g. $(b,Oslo). Defaults to locating you by IP.")

let units_arg =
  Arg.(
    value
    & opt (some string) None
    & info [ "u"; "units" ] ~docv:"UNITS"
        ~doc:"Either $(b,celsius) or $(b,fahrenheit).")

let theme_arg =
  Arg.(
    value
    & opt (some string) None
    & info [ "t"; "theme" ] ~docv:"THEME"
        ~doc:"Colour palette: $(b,mocha), $(b,nord), $(b,gruvbox) or $(b,mono).")

let banner_arg =
  Arg.(
    value
    & opt (some string) None
    & info [ "b"; "banner" ] ~docv:"TEXT" ~doc:"Text to draw in the block font.")

let no_color_arg =
  Arg.(value & flag & info [ "no-color" ] ~doc:"Disable colour output.")

(* ---------- default command: the dashboard ---------- *)

let once_arg =
  Arg.(
    value & flag
    & info [ "1"; "once" ]
        ~doc:"Print one frame and exit instead of running the live dashboard.")

let width_arg =
  Arg.(
    value
    & opt (some int) None
    & info [ "width" ] ~docv:"COLS"
        ~doc:"Render at a fixed width. Implies $(b,--once).")

let dashboard place units theme banner no_color once width =
  let cfg = effective ?place ?units ?theme ?banner ~no_color () in
  (* Piping into a file or a pager cannot host a live TUI, so redirected output
     degrades to a single frame rather than spraying escape sequences. *)
  let interactive = Unix.isatty Unix.stdout in
  if once || width <> None || not interactive then Tui.render_once ?width cfg
  else Tui.run cfg;
  0

let dashboard_term =
  Term.(
    const dashboard $ place_arg $ units_arg $ theme_arg $ banner_arg
    $ no_color_arg $ once_arg $ width_arg)

let dashboard_info =
  Cmd.info "kimu" ~version
    ~doc:"A terminal homepage: weather, system health and notes at a glance"
    ~man:
      [
        `S Manpage.s_description;
        `P
          "Running $(mname) with no arguments opens the live dashboard. Press \
           $(b,q) to quit, $(b,r) to force a refresh and $(b,t) to cycle \
           themes.";
        `P
          "Settings live in \\$XDG_CONFIG_HOME/kimu/config.json; run $(mname) \
           $(b,config init) to write a starting point. Flags override the file \
           for one run without changing it.";
        `S Manpage.s_examples;
        `Pre
          "  kimu\n\
          \  kimu --once --place Oslo --units fahrenheit\n\
          \  kimu note add \"renew the domain\"";
        `S Manpage.s_bugs;
        `P "Report issues at https://codeberg.org/yuvich/Kimu/issues";
      ]

(* ---------- notes ---------- *)

let start_color () =
  Ansi.set_mode (Ansi.detect ~isatty:(Unix.isatty Unix.stdout) ());
  Theme.default

let note_add words =
  let text = String.trim (String.concat " " words) in
  if text = "" then begin
    warn "nothing to add";
    1
  end
  else begin
    let notes = Notes.add text in
    let t = start_color () in
    (match List.rev notes with
    | n :: _ ->
        Printf.printf "%s %s\n"
          (Ansi.style ~fg:t.Theme.good (Printf.sprintf "added #%d" n.Notes.id))
          (Ansi.style ~fg:t.Theme.text n.Notes.text)
    | [] -> ());
    0
  end

let note_list () =
  let t = start_color () in
  let notes = Notes.load () in
  if notes = [] then print_endline "no notes"
  else begin
    let now = Unix.time () in
    List.iter
      (fun (n : Notes.note) ->
        Printf.printf "%s  %s  %s\n"
          (Ansi.style ~fg:t.Theme.muted (Printf.sprintf "%3d" n.Notes.id))
          (Ansi.style ~fg:t.Theme.text n.Notes.text)
          (Ansi.style ~fg:t.Theme.muted (Pretty.ago ~now n.Notes.created)))
      notes
  end;
  0

let note_rm id =
  match Notes.remove id with
  | Some _ ->
      Printf.printf "removed #%d\n" id;
      0
  | None ->
      warn (Printf.sprintf "no note with id %d" id);
      1

let note_clear () =
  let n = Notes.count () in
  Notes.clear ();
  Printf.printf "cleared %d note%s\n" n (if n = 1 then "" else "s");
  0

let notes_cmd =
  let add =
    Cmd.v
      (Cmd.info "add" ~doc:"Pin a note to the inbox panel.")
      Term.(const note_add $ Arg.(non_empty & pos_all string [] & info [] ~docv:"TEXT"))
  in
  let list =
    Cmd.v
      (Cmd.info "list" ~doc:"List pinned notes with their ids.")
      Term.(const note_list $ const ())
  in
  let rm =
    Cmd.v
      (Cmd.info "rm" ~doc:"Remove a note by id.")
      Term.(const note_rm $ Arg.(required & pos 0 (some int) None & info [] ~docv:"ID"))
  in
  let clear =
    Cmd.v (Cmd.info "clear" ~doc:"Remove every note.") Term.(const note_clear $ const ())
  in
  Cmd.group
    (Cmd.info "note" ~doc:"Manage the notes shown in the inbox panel.")
    ~default:Term.(const note_list $ const ())
    [ add; list; rm; clear ]

(* ---------- config ---------- *)

let config_path () =
  print_endline (Paths.config_file ());
  0

let config_init () =
  let path = Paths.config_file () in
  if Sys.file_exists path then begin
    warn (Printf.sprintf "%s already exists, leaving it alone" path);
    1
  end
  else begin
    Config.write Config.default;
    Printf.printf "wrote %s\n" path;
    0
  end

let config_show () =
  let cfg, problem = Config.load () in
  Option.iter warn problem;
  print_endline (Yojson.Safe.pretty_to_string (Config.to_json cfg));
  0

let config_cmd =
  let path =
    Cmd.v (Cmd.info "path" ~doc:"Print the config file path.") Term.(const config_path $ const ())
  in
  let init =
    Cmd.v (Cmd.info "init" ~doc:"Write a default config file.") Term.(const config_init $ const ())
  in
  let show =
    Cmd.v
      (Cmd.info "show" ~doc:"Print the settings actually in effect.")
      Term.(const config_show $ const ())
  in
  Cmd.group
    (Cmd.info "config" ~doc:"Inspect and create the config file.")
    ~default:Term.(const config_show $ const ())
    [ path; init; show ]

(* ---------- entry ---------- *)

let () =
  let cmd = Cmd.group dashboard_info ~default:dashboard_term [ notes_cmd; config_cmd ] in
  exit (Cmd.eval' cmd)
