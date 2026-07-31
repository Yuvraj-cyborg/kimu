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
            rows)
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

let () =
  test_font ();
  test_sky_art ();
  test_banner ();
  test_notes ();
  test_config ();
  if !failures > 0 then begin
    Printf.printf "\n%d check(s) failed\n" !failures;
    exit 1
  end
  else print_endline "all checks passed"
