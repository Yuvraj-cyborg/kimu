(* ANSI escape sequences: colour, attributes and terminal control.

   Colours are authored once as RGB and downgraded at render time to whatever
   the terminal actually supports, so themes never have to be written twice. *)

type color = Default | Rgb of int * int * int

type mode =
  | Truecolor  (** 24-bit, the modern default *)
  | Ansi256  (** xterm-256 cube, close enough for gauges *)
  | Mono  (** no colour at all: pipes, dumb terminals, NO_COLOR *)

let mode = ref Truecolor

let getenv k = match Sys.getenv_opt k with Some v -> v | None -> ""

let contains ~needle s =
  let n = String.length needle and m = String.length s in
  let rec go i = i + n <= m && (String.sub s i n = needle || go (i + 1)) in
  n = 0 || go 0

(* A --no-color flag has to outrank detection, and detection runs later inside
   the TUI, so the override is recorded rather than applied immediately. *)
let forced = ref None
let force m = forced := Some m

(* Respect an explicit override, then NO_COLOR, then trust COLORTERM, then fall
   back on TERM. *)
let detect ?(isatty = true) () =
  match !forced with
  | Some m -> m
  | None ->
  let term = getenv "TERM" in
  if (not isatty) || getenv "NO_COLOR" <> "" || term = "dumb" || term = "" then
    Mono
  else
    let ct = getenv "COLORTERM" in
    if contains ~needle:"truecolor" ct || contains ~needle:"24bit" ct then
      Truecolor
    else if contains ~needle:"kitty" term || contains ~needle:"alacritty" term
    then Truecolor
    else if contains ~needle:"256" term then Ansi256
    else Ansi256

let set_mode m = mode := m

(* Nearest xterm-256 index: grey ramp for neutral colours, 6x6x6 cube
   otherwise. *)
let to_256 r g b =
  if abs (r - g) < 8 && abs (g - b) < 8 then
    if r < 8 then 16
    else if r > 248 then 231
    else 232 + ((r - 8) * 24 / 247)
  else 16 + (36 * (r * 5 / 255)) + (6 * (g * 5 / 255)) + (b * 5 / 255)

let color_code ~bg c =
  match (!mode, c) with
  | Mono, _ | _, Default -> ""
  | Truecolor, Rgb (r, g, b) ->
      Printf.sprintf "\027[%d;2;%d;%d;%dm" (if bg then 48 else 38) r g b
  | Ansi256, Rgb (r, g, b) ->
      Printf.sprintf "\027[%d;5;%dm" (if bg then 48 else 38) (to_256 r g b)

let fg c = color_code ~bg:false c
let bg c = color_code ~bg:true c
let attr code = if !mode = Mono then "" else code
let reset = "\027[0m"
let bold = "\027[1m"
let dim = "\027[2m"
let italic = "\027[3m"
let underline = "\027[4m"

(* Wrap [s] in the requested styling and always close it, so a styled cell can
   never leak colour into its neighbour. *)
let style ?(fg = Default) ?(bg = Default) ?(bold = false) ?(dim = false)
    ?(italic = false) ?(underline = false) s =
  if !mode = Mono then s
  else
    let parts =
      [
        color_code ~bg:false fg;
        color_code ~bg:true bg;
        (if bold then "\027[1m" else "");
        (if dim then "\027[2m" else "");
        (if italic then "\027[3m" else "");
        (if underline then "\027[4m" else "");
      ]
    in
    let prefix = String.concat "" parts in
    if prefix = "" then s else prefix ^ s ^ reset

(* Screen and cursor control. The alternate screen keeps the dashboard from
   scrolling the user's shell history away. *)
let alt_screen_enter = "\027[?1049h"
let alt_screen_leave = "\027[?1049l"
let cursor_hide = "\027[?25l"
let cursor_show = "\027[?25h"
let clear_screen = "\027[2J"
let clear_below = "\027[0J"
let home = "\027[H"
let move row col = Printf.sprintf "\027[%d;%dH" row col
