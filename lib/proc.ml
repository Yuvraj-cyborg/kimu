(* Reading from files and subprocesses.

   Every accessor returns an option and swallows its own errors: a dashboard
   that cannot read one metric should render the rest of the screen with that
   panel showing "n/a", never crash or spill a stack trace over the UI. *)

let read_file path =
  try
    let ic = open_in_bin path in
    Fun.protect
      ~finally:(fun () -> close_in_noerr ic)
      (fun () -> Some (In_channel.input_all ic))
  with _ -> None

(* stderr is discarded so a probe that is missing on this machine cannot
   scribble over the alternate screen. *)
let read_command cmd =
  try
    let ic = Unix.open_process_in (cmd ^ " 2>/dev/null") in
    let out = try In_channel.input_all ic with _ -> "" in
    match Unix.close_process_in ic with
    | Unix.WEXITED 0 -> Some out
    | _ -> None
  with _ -> None

let read_command_trim cmd =
  match read_command cmd with
  | Some s -> (
      match String.trim s with "" -> None | s -> Some s)
  | None -> None

let lines s =
  String.split_on_char '\n' s |> List.filter (fun l -> String.trim l <> "")

(* Split on runs of any whitespace, which is what every one of these command
   outputs uses to separate columns. *)
let fields s =
  let out = ref [] and buf = Buffer.create 16 in
  let flush () =
    if Buffer.length buf > 0 then begin
      out := Buffer.contents buf :: !out;
      Buffer.clear buf
    end
  in
  String.iter
    (fun c ->
      match c with
      | ' ' | '\t' | '\r' | '\n' -> flush ()
      | c -> Buffer.add_char buf c)
    s;
  flush ();
  List.rev !out

let nth_opt l n = List.nth_opt l n

(* Strip anything that is not part of a number, so "12%;" and "230593." parse
   without each caller writing its own cleanup. *)
let number_of_string s =
  let buf = Buffer.create (String.length s) in
  String.iter
    (fun c ->
      if (c >= '0' && c <= '9') || c = '.' || c = '-' then Buffer.add_char buf c)
    s;
  float_of_string_opt (Buffer.contents buf)

let int_of_string_loose s =
  match number_of_string s with Some f -> Some (int_of_float f) | None -> None

(* Substring search, returning the index just past the match. *)
let after ~needle s =
  let n = String.length needle and m = String.length s in
  let rec go i =
    if i + n > m then None
    else if String.sub s i n = needle then Some (i + n)
    else go (i + 1)
  in
  if n = 0 then Some 0 else go 0

let slice_after ~needle s =
  match after ~needle s with
  | Some i -> Some (String.sub s i (String.length s - i))
  | None -> None
