(* Where kimu keeps its state: $XDG_CONFIG_HOME/kimu, or ~/.config/kimu. *)

let home () =
  match Sys.getenv_opt "HOME" with
  | Some h when h <> "" -> h
  | _ -> ( try Unix.getpwuid (Unix.getuid ()) |> fun p -> p.Unix.pw_dir with _ -> ".")

let config_dir () =
  match Sys.getenv_opt "KIMU_CONFIG_DIR" with
  | Some d when d <> "" -> d
  | _ -> (
      match Sys.getenv_opt "XDG_CONFIG_HOME" with
      | Some x when x <> "" -> Filename.concat x "kimu"
      | _ -> Filename.concat (Filename.concat (home ()) ".config") "kimu")

let rec mkdir_p path =
  if path <> "/" && path <> "." && path <> "" && not (Sys.file_exists path) then begin
    mkdir_p (Filename.dirname path);
    try Unix.mkdir path 0o755 with Unix.Unix_error (Unix.EEXIST, _, _) -> ()
  end

let config_file () = Filename.concat (config_dir ()) "config.json"
let notes_file () = Filename.concat (config_dir ()) "notes.json"

(* Write via a temporary file and rename, so a reader (the running dashboard)
   never observes a half-written file when the CLI edits notes underneath it. *)
let write_atomic path contents =
  mkdir_p (Filename.dirname path);
  let tmp = path ^ ".tmp" in
  let oc = open_out_bin tmp in
  Fun.protect
    ~finally:(fun () -> close_out_noerr oc)
    (fun () -> output_string oc contents);
  Sys.rename tmp path
