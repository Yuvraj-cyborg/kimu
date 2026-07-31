(* ASCII art: a six-row block font for the banner and five-row weather glyphs.

   The banner is drawn from a font rather than a single baked-in "KIMU" so the
   greeting can be anything the user puts in their config. Every glyph's rows
   are the same width, which is what lets [banner] concatenate them column by
   column without measuring. *)

let glyph_height = 6

(* ANSI Shadow style: heavy blocks with a drop shadow drawn in box characters. *)
let font =
  [
    ( 'A',
      [|
        " █████╗ ";
        "██╔══██╗";
        "███████║";
        "██╔══██║";
        "██║  ██║";
        "╚═╝  ╚═╝";
      |] );
    ( 'B',
      [|
        "██████╗ ";
        "██╔══██╗";
        "██████╔╝";
        "██╔══██╗";
        "██████╔╝";
        "╚═════╝ ";
      |] );
    ( 'C',
      [|
        " ██████╗";
        "██╔════╝";
        "██║     ";
        "██║     ";
        "╚██████╗";
        " ╚═════╝";
      |] );
    ( 'D',
      [|
        "██████╗ ";
        "██╔══██╗";
        "██║  ██║";
        "██║  ██║";
        "██████╔╝";
        "╚═════╝ ";
      |] );
    ( 'E',
      [|
        "███████╗";
        "██╔════╝";
        "█████╗  ";
        "██╔══╝  ";
        "███████╗";
        "╚══════╝";
      |] );
    ( 'F',
      [|
        "███████╗";
        "██╔════╝";
        "█████╗  ";
        "██╔══╝  ";
        "██║     ";
        "╚═╝     ";
      |] );
    ( 'G',
      [|
        " ██████╗ ";
        "██╔════╝ ";
        "██║  ███╗";
        "██║   ██║";
        "╚██████╔╝";
        " ╚═════╝ ";
      |] );
    ( 'H',
      [|
        "██╗  ██╗";
        "██║  ██║";
        "███████║";
        "██╔══██║";
        "██║  ██║";
        "╚═╝  ╚═╝";
      |] );
    ('I', [| "██╗"; "██║"; "██║"; "██║"; "██║"; "╚═╝" |]);
    ( 'J',
      [|
        "     ██╗";
        "     ██║";
        "     ██║";
        "██   ██║";
        "╚█████╔╝";
        " ╚════╝ ";
      |] );
    ( 'K',
      [|
        "██╗  ██╗";
        "██║ ██╔╝";
        "█████╔╝ ";
        "██╔═██╗ ";
        "██║  ██╗";
        "╚═╝  ╚═╝";
      |] );
    ( 'L',
      [|
        "██╗     ";
        "██║     ";
        "██║     ";
        "██║     ";
        "███████╗";
        "╚══════╝";
      |] );
    ( 'M',
      [|
        "███╗   ███╗";
        "████╗ ████║";
        "██╔████╔██║";
        "██║╚██╔╝██║";
        "██║ ╚═╝ ██║";
        "╚═╝     ╚═╝";
      |] );
    ( 'N',
      [|
        "███╗   ██╗";
        "████╗  ██║";
        "██╔██╗ ██║";
        "██║╚██╗██║";
        "██║ ╚████║";
        "╚═╝  ╚═══╝";
      |] );
    ( 'O',
      [|
        " ██████╗ ";
        "██╔═══██╗";
        "██║   ██║";
        "██║   ██║";
        "╚██████╔╝";
        " ╚═════╝ ";
      |] );
    ( 'P',
      [|
        "██████╗ ";
        "██╔══██╗";
        "██████╔╝";
        "██╔═══╝ ";
        "██║     ";
        "╚═╝     ";
      |] );
    ( 'Q',
      [|
        " ██████╗ ";
        "██╔═══██╗";
        "██║   ██║";
        "██║▄▄ ██║";
        "╚██████╔╝";
        " ╚══▀▀═╝ ";
      |] );
    ( 'R',
      [|
        "██████╗ ";
        "██╔══██╗";
        "██████╔╝";
        "██╔══██╗";
        "██║  ██║";
        "╚═╝  ╚═╝";
      |] );
    ( 'S',
      [|
        "███████╗";
        "██╔════╝";
        "███████╗";
        "╚════██║";
        "███████║";
        "╚══════╝";
      |] );
    ( 'T',
      [|
        "████████╗";
        "╚══██╔══╝";
        "   ██║   ";
        "   ██║   ";
        "   ██║   ";
        "   ╚═╝   ";
      |] );
    ( 'U',
      [|
        "██╗   ██╗";
        "██║   ██║";
        "██║   ██║";
        "██║   ██║";
        "╚██████╔╝";
        " ╚═════╝ ";
      |] );
    ( 'V',
      [|
        "██╗   ██╗";
        "██║   ██║";
        "██║   ██║";
        "╚██╗ ██╔╝";
        " ╚████╔╝ ";
        "  ╚═══╝  ";
      |] );
    ( 'W',
      [|
        "██╗    ██╗";
        "██║    ██║";
        "██║ █╗ ██║";
        "██║███╗██║";
        "╚███╔███╔╝";
        " ╚══╝╚══╝ ";
      |] );
    ( 'X',
      [|
        "██╗  ██╗";
        "╚██╗██╔╝";
        " ╚███╔╝ ";
        " ██╔██╗ ";
        "██╔╝ ██╗";
        "╚═╝  ╚═╝";
      |] );
    ( 'Y',
      [|
        "██╗   ██╗";
        "╚██╗ ██╔╝";
        " ╚████╔╝ ";
        "  ╚██╔╝  ";
        "   ██║   ";
        "   ╚═╝   ";
      |] );
    ( 'Z',
      [|
        "███████╗";
        "╚══███╔╝";
        "  ███╔╝ ";
        " ███╔╝  ";
        "███████╗";
        "╚══════╝";
      |] );
    ( '0',
      [|
        " ██████╗ ";
        "██╔═████╗";
        "██║██╔██║";
        "████╔╝██║";
        "╚██████╔╝";
        " ╚═════╝ ";
      |] );
    ('1', [| " ██╗"; "███║"; "╚██║"; " ██║"; " ██║"; " ╚═╝" |]);
    ( '2',
      [|
        "██████╗ ";
        "╚════██╗";
        " █████╔╝";
        "██╔═══╝ ";
        "███████╗";
        "╚══════╝";
      |] );
    ( '3',
      [|
        "██████╗ ";
        "╚════██╗";
        " █████╔╝";
        " ╚═══██╗";
        "██████╔╝";
        "╚═════╝ ";
      |] );
    ( '4',
      [|
        "██╗  ██╗";
        "██║  ██║";
        "███████║";
        "╚════██║";
        "     ██║";
        "     ╚═╝";
      |] );
    ( '5',
      [|
        "███████╗";
        "██╔════╝";
        "███████╗";
        "╚════██║";
        "███████║";
        "╚══════╝";
      |] );
    ( '6',
      [|
        " ██████╗ ";
        "██╔════╝ ";
        "███████╗ ";
        "██╔═══██╗";
        "╚██████╔╝";
        " ╚═════╝ ";
      |] );
    ( '7',
      [|
        "███████╗";
        "╚════██║";
        "    ██╔╝";
        "   ██╔╝ ";
        "   ██║  ";
        "   ╚═╝  ";
      |] );
    ( '8',
      [|
        " █████╗ ";
        "██╔══██╗";
        "╚█████╔╝";
        "██╔══██╗";
        "╚█████╔╝";
        " ╚════╝ ";
      |] );
    ( '9',
      [|
        " █████╗ ";
        "██╔══██╗";
        "╚██████║";
        " ╚═══██║";
        " █████╔╝";
        " ╚════╝ ";
      |] );
    (' ', [| "    "; "    "; "    "; "    "; "    "; "    " |]);
    ('.', [| "    "; "    "; "    "; "    "; "██╗ "; "╚═╝ " |]);
    ('!', [| "██╗ "; "██║ "; "██║ "; "╚═╝ "; "██╗ "; "╚═╝ " |]);
    (':', [| "    "; "██╗ "; "╚═╝ "; "██╗ "; "╚═╝ "; "    " |]);
    ( '-',
      [| "       "; "       "; "█████╗ "; "╚════╝ "; "       "; "       " |] );
    ( '?',
      [|
        "██████╗ ";
        "╚════██╗";
        "  ▄███╔╝";
        "  ▀▀══╝ ";
        "  ██╗   ";
        "  ╚═╝   ";
      |] );
  ]

let glyph c =
  match List.assoc_opt (Char.uppercase_ascii c) font with
  | Some g -> g
  | None -> List.assoc ' ' font

(* Render [text] as six rows of block letters. Unsupported characters render as
   blanks rather than breaking the row alignment. *)
let banner text =
  if text = "" then []
  else
    let glyphs = List.init (String.length text) (fun i -> glyph text.[i]) in
    List.init glyph_height (fun row ->
        String.concat "" (List.map (fun g -> g.(row)) glyphs))

let banner_width text =
  match banner text with [] -> 0 | row :: _ -> Text.width row

type sky =
  | Clear
  | PartlyCloudy
  | Cloudy
  | Fog
  | Drizzle
  | Rain
  | Snow
  | Thunder
  | Unknown

let sky_art_width = 12

(* Five rows, every one exactly [sky_art_width] columns so the text beside the
   glyph starts at the same column whatever the weather is doing. *)
let clear_day =
  [
    "    \\   /   ";
    "     .-.    ";
    "  ― (   ) ― ";
    "     `-'    ";
    "    /   \\   ";
  ]

let clear_night =
  [
    "    ▄▀▀▄    ";
    "   █▀       ";
    "   █        ";
    "   █▄       ";
    "    ▀▄▄▀    ";
  ]

let partly_cloudy_day =
  [
    "   \\  /     ";
    " _ /\"\".-.   ";
    "   \\_(   ). ";
    "   /(___(__)";
    "            ";
  ]

let partly_cloudy_night =
  [
    "   ▄▀▄      ";
    "  █▀  .-.   ";
    "   ▀▄(   ). ";
    "   /(___(__)";
    "            ";
  ]

let cloudy =
  [
    "            ";
    "    .--.    ";
    " .-(    ).  ";
    "(___.__)__) ";
    "            ";
  ]

let fog =
  [
    "            ";
    " _ - _ - _ -";
    "   _ - _ -  ";
    " _ - _ - _ -";
    "            ";
  ]

let drizzle =
  [
    "     .-.    ";
    "    (   ).  ";
    "   (___(__) ";
    "    ' ' ' ' ";
    "            ";
  ]

let rain =
  [
    "     .-.    ";
    "    (   ).  ";
    "   (___(__) ";
    "   ' ' ' '  ";
    "  ' ' ' '   ";
  ]

let snow =
  [
    "     .-.    ";
    "    (   ).  ";
    "   (___(__) ";
    "    *  *  * ";
    "   *  *  *  ";
  ]

let thunder =
  [
    "     .-.    ";
    "    (   ).  ";
    "   (___(__) ";
    "    /_/_/_  ";
    "     / /    ";
  ]

let unknown =
  [
    "            ";
    "    .-.     ";
    "   ( ? )    ";
    "    `-'     ";
    "            ";
  ]

let sky_art ~day = function
  | Clear -> if day then clear_day else clear_night
  | PartlyCloudy -> if day then partly_cloudy_day else partly_cloudy_night
  | Cloudy -> cloudy
  | Fog -> fog
  | Drizzle -> drizzle
  | Rain -> rain
  | Snow -> snow
  | Thunder -> thunder
  | Unknown -> unknown

(* Colour masks.

   Tinting each glyph a single colour made rain and snow read as grey mush and
   left overcast looking like no colour at all. Instead every art has a mask of
   identical shape, one key character per art character, so a storm can be a
   grey cloud with yellow bolts under it.

   Keys: s sun body, r ray, m moon, c cloud, d raindrop, w snowflake, b bolt,
   f fog, space for "leave it uncoloured". *)

let clear_day_mask =
  [ "    r   r   "; "     sss    "; "  r s   s r "; "     sss    "; "    r   r   " ]

let clear_night_mask =
  [ "    mmmm    "; "   mm       "; "   m        "; "   mm       "; "    mmmm    " ]

let partly_cloudy_day_mask =
  [ "   r  r     "; " r rssccc   "; "   rcc   cc "; "   rcccccccc"; "            " ]

let partly_cloudy_night_mask =
  [ "   mmm      "; "  mm  ccc   "; "   mmc   cc "; "   ccccccccc"; "            " ]

let cloudy_mask =
  [ "            "; "    cccc    "; " ccc    cc  "; "ccccccccccc "; "            " ]

let fog_mask =
  [ "            "; " f f f f f f"; "   f f f f  "; " f f f f f f"; "            " ]

let drizzle_mask =
  [ "     ccc    "; "    c   cc  "; "   cccccccc "; "    d d d d "; "            " ]

let rain_mask =
  [ "     ccc    "; "    c   cc  "; "   cccccccc "; "   d d d d  "; "  d d d d   " ]

let snow_mask =
  [ "     ccc    "; "    c   cc  "; "   cccccccc "; "    w  w  w "; "   w  w  w  " ]

let thunder_mask =
  [ "     ccc    "; "    c   cc  "; "   cccccccc "; "    bbbbbb  "; "     b b    " ]

let unknown_mask =
  [ "            "; "    ccc     "; "   c c c    "; "    ccc     "; "            " ]

let sky_mask ~day = function
  | Clear -> if day then clear_day_mask else clear_night_mask
  | PartlyCloudy -> if day then partly_cloudy_day_mask else partly_cloudy_night_mask
  | Cloudy -> cloudy_mask
  | Fog -> fog_mask
  | Drizzle -> drizzle_mask
  | Rain -> rain_mask
  | Snow -> snow_mask
  | Thunder -> thunder_mask
  | Unknown -> unknown_mask

let mask_color (theme : Theme.t) = function
  | 's' -> Some theme.warn
  | 'r' -> Some theme.accent_alt
  | 'm' -> Some theme.text
  | 'c' -> Some theme.muted
  | 'd' -> Some theme.title
  | 'w' -> Some theme.text
  | 'b' -> Some theme.warn
  | 'f' -> Some theme.muted
  | _ -> None

(* Walk the art and its mask together, emitting an escape only where the colour
   changes. Returning to "no colour" resets just the foreground, so this can be
   nested inside other styling without clearing it. *)
let paint_row theme mask row =
  if Ansi.(!mode = Mono) then row
  else begin
    let buf = Buffer.create 160 in
    let last = ref None in
    List.iteri
      (fun i c ->
        let key = if i < String.length mask then mask.[i] else ' ' in
        let code =
          match mask_color theme key with Some col -> Ansi.fg col | None -> Ansi.fg_default
        in
        if !last <> Some code then begin
          Buffer.add_string buf code;
          last := Some code
        end;
        Buffer.add_string buf c)
      (Text.chars row);
    Buffer.add_string buf Ansi.reset;
    Buffer.contents buf
  end

let sky_art_painted theme ~day sky =
  List.map2 (paint_row theme) (sky_mask ~day sky) (sky_art ~day sky)

(* The banner sweeps warm to cool across its width rather than sitting in one
   flat colour, which is what a block-letter logo wants. *)
let banner_painted (theme : Theme.t) text =
  List.map
    (Ansi.gradient ~bold:true [ theme.accent_alt; theme.accent; theme.title ])
    (banner text)
