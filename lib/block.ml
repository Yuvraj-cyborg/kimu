(* Rectangular blocks of pre-rendered text.

   Every block knows its own column count and every line in it is exactly that
   wide, which is what lets [hcat] set panels side by side without measuring
   anything again. *)

type t = { width : int; lines : string list }

let make width lines = { width; lines = List.map (Text.fit width) lines }
let height b = List.length b.lines
let blank width height = { width; lines = List.init height (fun _ -> Text.spaces width) }
let render b = String.concat "\n" b.lines

let pad_height h b =
  if height b >= h then { b with lines = List.filteri (fun i _ -> i < h) b.lines }
  else
    {
      b with
      lines = b.lines @ List.init (h - height b) (fun _ -> Text.spaces b.width);
    }

(* Set blocks side by side, growing the short ones to match the tallest. *)
let hcat ?(gap = 0) blocks =
  match List.filter (fun b -> b.width > 0) blocks with
  | [] -> { width = 0; lines = [] }
  | blocks ->
      let h = List.fold_left (fun a b -> max a (height b)) 0 blocks in
      let blocks = List.map (pad_height h) blocks in
      let sep = Text.spaces gap in
      let width =
        List.fold_left (fun a b -> a + b.width) 0 blocks
        + (gap * (List.length blocks - 1))
      in
      let lines =
        List.init h (fun i ->
            String.concat sep (List.map (fun b -> List.nth b.lines i) blocks))
      in
      { width; lines }

(* Stack blocks, widening narrow ones to the widest. *)
let vcat ?(gap = 0) blocks =
  match List.filter (fun b -> b.lines <> []) blocks with
  | [] -> { width = 0; lines = [] }
  | blocks ->
      let width = List.fold_left (fun a b -> max a b.width) 0 blocks in
      let spacer = List.init gap (fun _ -> Text.spaces width) in
      let lines =
        List.concat
          (List.mapi
             (fun i b ->
               let padded = List.map (Text.fit width) b.lines in
               if i = 0 then padded else spacer @ padded)
             blocks)
      in
      { width; lines }

let dashes n = if n <= 0 then "" else String.concat "" (List.init n (fun _ -> "─"))

(* A titled, rounded panel. The title rides in the top border and an optional
   footer rides right-aligned in the bottom one, which buys back two rows of
   vertical space compared with putting them inside the box. *)
let panel ~(theme : Theme.t) ?title ?footer ~width content =
  let width = max 6 width in
  let inner = width - 4 in
  let b s = Ansi.style ~fg:theme.border s in
  let top =
    match title with
    | Some t when Text.width t <= inner ->
        let t = String.uppercase_ascii t in
        let fill = width - 5 - Text.width t in
        b "╭─ " ^ Ansi.style ~fg:theme.title ~bold:true t ^ b (" " ^ dashes fill ^ "╮")
    | _ -> b ("╭" ^ dashes (width - 2) ^ "╮")
  in
  let bottom =
    match footer with
    | Some f when Text.width f + 5 <= width ->
        let fill = width - 5 - Text.width f in
        b ("╰" ^ dashes fill ^ " ")
        ^ Ansi.style ~fg:theme.muted f
        ^ b " ─╯"
    | _ -> b ("╰" ^ dashes (width - 2) ^ "╯")
  in
  let body =
    List.map (fun l -> b "│ " ^ Text.fit inner l ^ b " │") content
  in
  { width; lines = (top :: body) @ [ bottom ] }

let partials = [| ""; "▏"; "▎"; "▍"; "▌"; "▋"; "▊"; "▉" |]

(* A horizontal bar. In colour, fill and track are the same solid block in two
   colours and the fractional cell is drawn as a partial block over the track,
   so the bar reads as one continuous run. Without colour that would collapse
   into an undifferentiated row of blocks, so the track becomes a lighter
   character instead — and nothing emits an escape, which is what --no-color
   and a redirected pipe are asking for. *)
let gauge ~(theme : Theme.t) ~width ~color ratio =
  let w = max 1 width in
  let r = if ratio < 0. then 0. else if ratio > 1. then 1. else ratio in
  let eighths = int_of_float (Float.round (r *. float_of_int w *. 8.)) in
  let full = min w (eighths / 8) in
  let rem = if full >= w then 0 else eighths mod 8 in
  let buf = Buffer.create 96 in
  let mono = Ansi.(!mode = Mono) in
  if not mono then Buffer.add_string buf (Ansi.fg color);
  for _ = 1 to full do
    Buffer.add_string buf "█"
  done;
  let used = ref full in
  if rem > 0 then begin
    if not mono then Buffer.add_string buf (Ansi.bg theme.track);
    Buffer.add_string buf partials.(rem);
    if not mono then Buffer.add_string buf Ansi.reset;
    incr used
  end;
  if not mono then Buffer.add_string buf (Ansi.fg theme.track);
  for _ = !used + 1 to w do
    Buffer.add_string buf (if mono then "░" else "█")
  done;
  if not mono then Buffer.add_string buf Ansi.reset;
  Buffer.contents buf
