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

let () =
  test_font ();
  test_sky_art ();
  test_banner ();
  if !failures > 0 then begin
    Printf.printf "\n%d check(s) failed\n" !failures;
    exit 1
  end
  else print_endline "all checks passed"
