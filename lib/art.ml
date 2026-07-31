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

(* Weather art is tinted as a whole: a warm sun, a cool moon, grey cloud. *)
let sky_color (theme : Theme.t) ~day = function
  | Clear -> if day then theme.warn else theme.title
  | PartlyCloudy -> if day then theme.accent_alt else theme.title
  | Cloudy | Fog -> theme.muted
  | Drizzle | Rain -> theme.title
  | Snow -> theme.text
  | Thunder -> theme.crit
  | Unknown -> theme.muted
