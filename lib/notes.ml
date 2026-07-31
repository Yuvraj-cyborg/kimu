(* The notification feed: short pinned notes the dashboard shows on landing.

   Notes live in a JSON file rather than in the dashboard process so that
   `kimu note add` from any shell shows up on the next refresh of an already
   running dashboard. *)

type note = { id : int; text : string; created : float }

let to_json n =
  `Assoc
    [ ("id", `Int n.id); ("text", `String n.text); ("created", `Float n.created) ]

let of_json = function
  | `Assoc _ as j -> (
      let get k = match j with `Assoc l -> List.assoc_opt k l | _ -> None in
      let text = match get "text" with Some (`String s) -> Some s | _ -> None in
      match text with
      | None -> None
      | Some text ->
          let id = match get "id" with Some (`Int i) -> i | _ -> 0 in
          let created =
            match get "created" with
            | Some (`Float f) -> f
            | Some (`Int i) -> float_of_int i
            | _ -> 0.
          in
          Some { id; text; created })
  | _ -> None

(* A malformed or missing store reads as empty rather than raising: a corrupt
   notes file should cost the user their notes panel, not the dashboard. *)
let load () =
  match Proc.read_file (Paths.notes_file ()) with
  | None -> []
  | Some s -> (
      try
        match Yojson.Safe.from_string s with
        | `List items -> List.filter_map of_json items
        | _ -> []
      with _ -> [])

let save notes =
  let json = `List (List.map to_json notes) in
  Paths.write_atomic (Paths.notes_file ()) (Yojson.Safe.pretty_to_string json ^ "\n")

let next_id notes =
  1 + List.fold_left (fun acc n -> max acc n.id) 0 notes

let add text =
  let text = String.trim text in
  if text = "" then load ()
  else begin
    let notes = load () in
    let note = { id = next_id notes; text; created = Unix.time () } in
    let notes = notes @ [ note ] in
    save notes;
    notes
  end

(* Returns None when the id is absent so the CLI can report an unknown id
   instead of silently succeeding. *)
let remove id =
  let notes = load () in
  if List.exists (fun n -> n.id = id) notes then begin
    let notes = List.filter (fun n -> n.id <> id) notes in
    save notes;
    Some notes
  end
  else None

let clear () = save []
let count () = List.length (load ())
