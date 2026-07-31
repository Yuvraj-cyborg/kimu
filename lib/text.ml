(* UTF-8 aware text measurement and fitting.

   Panel content carries SGR escape sequences by the time it reaches the
   layout, so every traversal here steps over escapes instead of counting
   them as visible columns. Get this wrong and every box border downstream
   drifts by the length of a colour code. *)

type token =
  | Esc of string  (** an SGR/CSI sequence: occupies no columns *)
  | Chr of string * int  (** one character and the columns it occupies *)

let is_csi_final c = c >= '@' && c <= '~'

(* Decode the UTF-8 sequence at [i], returning the codepoint and the index
   just past it. Malformed bytes are consumed one at a time so that a bad
   input can never stall a traversal. *)
let decode s i =
  let n = String.length s in
  let b0 = Char.code s.[i] in
  let cont j = if j < n then Char.code s.[j] land 0x3f else 0 in
  if b0 < 0x80 then (b0, i + 1)
  else if b0 land 0xe0 = 0xc0 && i + 1 < n then
    (((b0 land 0x1f) lsl 6) lor cont (i + 1), i + 2)
  else if b0 land 0xf0 = 0xe0 && i + 2 < n then
    ( ((b0 land 0x0f) lsl 12) lor (cont (i + 1) lsl 6) lor cont (i + 2),
      i + 3 )
  else if b0 land 0xf8 = 0xf0 && i + 3 < n then
    ( ((b0 land 0x07) lsl 18)
      lor (cont (i + 1) lsl 12)
      lor (cont (i + 2) lsl 6)
      lor cont (i + 3),
      i + 4 )
  else (b0, i + 1)

let in_range cp (lo, hi) = cp >= lo && cp <= hi

(* Ranges that terminals render double-width. The dashboard itself sticks to
   box-drawing glyphs, but user-supplied notes and place names can contain
   anything. *)
let wide_ranges =
  [
    (0x1100, 0x115f);
    (0x2e80, 0x303e);
    (0x3041, 0x33ff);
    (0x3400, 0x4dbf);
    (0x4e00, 0x9fff);
    (0xa000, 0xa4cf);
    (0xac00, 0xd7a3);
    (0xf900, 0xfaff);
    (0xfe10, 0xfe19);
    (0xfe30, 0xfe6f);
    (0xff00, 0xff60);
    (0xffe0, 0xffe6);
    (0x1f300, 0x1f64f);
    (0x1f900, 0x1f9ff);
    (0x20000, 0x3fffd);
  ]

let zero_ranges =
  [ (0x0300, 0x036f); (0x200b, 0x200f); (0xfe00, 0xfe0f); (0xfeff, 0xfeff) ]

let cp_width cp =
  if cp = 0 then 0
  else if cp < 32 || (cp >= 0x7f && cp < 0xa0) then 0
  else if List.exists (in_range cp) zero_ranges then 0
  else if List.exists (in_range cp) wide_ranges then 2
  else 1

(* Visible columns, ignoring escape sequences. *)
let width s =
  let n = String.length s in
  let rec go i acc =
    if i >= n then acc
    else if s.[i] = '\027' && i + 1 < n && s.[i + 1] = '[' then begin
      let j = ref (i + 2) in
      while !j < n && not (is_csi_final s.[!j]) do
        incr j
      done;
      go (if !j < n then !j + 1 else n) acc
    end
    else
      let cp, next = decode s i in
      go next (acc + cp_width cp)
  in
  go 0 0

let tokens s =
  let n = String.length s in
  let rec go i acc =
    if i >= n then List.rev acc
    else if s.[i] = '\027' && i + 1 < n && s.[i + 1] = '[' then begin
      let j = ref (i + 2) in
      while !j < n && not (is_csi_final s.[!j]) do
        incr j
      done;
      let stop = if !j < n then !j + 1 else n in
      go stop (Esc (String.sub s i (stop - i)) :: acc)
    end
    else
      let cp, next = decode s i in
      go next (Chr (String.sub s i (next - i), cp_width cp) :: acc)
  in
  go 0 []

(* Split into whole characters. Used by the painters, which colour art one
   character at a time and so must not cut a multi-byte sequence in half. *)
let chars s =
  let n = String.length s in
  let rec go i acc =
    if i >= n then List.rev acc
    else
      let _, next = decode s i in
      go next (String.sub s i (next - i) :: acc)
  in
  go 0 []

let spaces n = if n <= 0 then "" else String.make n ' '

let has_esc s = String.contains s '\027'

(* Cut to at most [maxw] columns. Escapes seen before the cut are kept so the
   surviving text still renders in its intended colour, and a reset is
   appended so the cut cannot bleed styling into the rest of the line. *)
let truncate ?(ellipsis = "") maxw s =
  if width s <= maxw then s
  else begin
    let budget = max 0 (maxw - width ellipsis) in
    let buf = Buffer.create (String.length s) in
    let used = ref 0 in
    let rec go = function
      | [] -> ()
      | Esc e :: rest ->
          Buffer.add_string buf e;
          go rest
      | Chr (c, w) :: rest ->
          if !used + w <= budget then begin
            Buffer.add_string buf c;
            used := !used + w;
            go rest
          end
    in
    go (tokens s);
    Buffer.add_string buf ellipsis;
    if has_esc s then Buffer.add_string buf "\027[0m";
    Buffer.contents buf
  end

(* Exactly [w] columns: cut what overflows, pad what falls short. *)
let fit ?ellipsis w s =
  let s = truncate ?ellipsis w s in
  s ^ spaces (w - width s)

let pad_left w s = spaces (w - width s) ^ truncate w s

let center w s =
  let s = truncate w s in
  let slack = w - width s in
  let left = slack / 2 in
  spaces left ^ s ^ spaces (slack - left)

(* Greedy word wrap on spaces, breaking over-long words mid-word so a single
   unbroken token can never overflow the panel. *)
let wrap w s =
  if w <= 0 then [ s ]
  else begin
    let words = String.split_on_char ' ' s |> List.filter (fun x -> x <> "") in
    let lines = ref [] and cur = ref "" in
    let flush () =
      if !cur <> "" then begin
        lines := !cur :: !lines;
        cur := ""
      end
    in
    let rec place word =
      if width word > w then begin
        flush ();
        lines := truncate w word :: !lines;
        let kept = truncate w word in
        let rest =
          String.sub word (String.length kept)
            (String.length word - String.length kept)
        in
        if rest <> "" then place rest
      end
      else if !cur = "" then cur := word
      else if width !cur + 1 + width word <= w then cur := !cur ^ " " ^ word
      else begin
        flush ();
        cur := word
      end
    in
    List.iter place words;
    flush ();
    match List.rev !lines with [] -> [ "" ] | l -> l
  end
