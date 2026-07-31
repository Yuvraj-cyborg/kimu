(* System health metrics for macOS and Linux.

   Everything is read through shell probes and /proc rather than C stubs, which
   keeps the build to pure OCaml. Each metric degrades to None on its own, so
   an unsupported platform loses one gauge instead of the whole panel. *)

type platform = Macos | Linux | Other

let platform =
  lazy
    (match Proc.read_command_trim "uname -s" with
    | Some "Darwin" -> Macos
    | Some "Linux" -> Linux
    | _ -> Other)

type cpu = { usage : float; cores : int; model : string }
type mem = { used : int64; total : int64 }
type disk = { used : int64; total : int64; mount : string }
type battery = { percent : int; charging : bool; plugged : bool }

type t = {
  host : string;
  os : string;
  uptime : int;  (** seconds since boot *)
  load : float * float * float;
  cpu : cpu option;
  mem : mem option;
  disk : disk option;
  battery : battery option;
}

let ratio used total =
  if Int64.compare total 0L <= 0 then 0.
  else Int64.to_float used /. Int64.to_float total

(* ---------- CPU ---------- *)

let cores () =
  match Lazy.force platform with
  | Macos -> (
      match Proc.read_command_trim "sysctl -n hw.ncpu" with
      | Some s -> Option.value ~default:1 (int_of_string_opt s)
      | None -> 1)
  | Linux | Other -> (
      match Proc.read_command_trim "nproc" with
      | Some s -> Option.value ~default:1 (int_of_string_opt s)
      | None -> 1)

let cpu_model () =
  match Lazy.force platform with
  | Macos ->
      Option.value ~default:"cpu"
        (Proc.read_command_trim "sysctl -n machdep.cpu.brand_string")
  | Linux | Other -> (
      match Proc.read_file "/proc/cpuinfo" with
      | None -> "cpu"
      | Some s -> (
          let line =
            List.find_opt
              (fun l -> Option.is_some (Proc.after ~needle:"model name" l))
              (Proc.lines s)
          in
          match line with
          | Some l -> (
              match String.index_opt l ':' with
              | Some i ->
                  String.trim (String.sub l (i + 1) (String.length l - i - 1))
              | None -> "cpu")
          | None -> "cpu"))

(* iostat's disk columns vary with how many drives are attached, but the
   trailing six are always "us sy id 1m 5m 15m", so idle is counted from the
   end. The command blocks for the one-second sample interval. *)
let macos_cpu_usage () =
  match Proc.read_command "iostat -c 2 -w 1" with
  | None -> None
  | Some out -> (
      match List.rev (Proc.lines out) with
      | last :: _ -> (
          let f = Proc.fields last in
          let n = List.length f in
          match Proc.nth_opt f (n - 4) with
          | Some idle -> (
              match float_of_string_opt idle with
              | Some idle -> Some (max 0. (min 1. ((100. -. idle) /. 100.)))
              | None -> None)
          | None -> None)
      | [] -> None)

(* /proc/stat is cumulative, so usage is the ratio of busy to total jiffies
   between two reads. The previous read is kept so steady-state sampling costs
   one file read rather than a sleep. *)
let prev_cpu = ref None

let linux_cpu_snapshot () =
  match Proc.read_file "/proc/stat" with
  | None -> None
  | Some s -> (
      match Proc.lines s with
      | line :: _ -> (
          match Proc.fields line with
          | _ :: nums ->
              let nums = List.filter_map float_of_string_opt nums in
              let total = List.fold_left ( +. ) 0. nums in
              let idle =
                match nums with
                | _ :: _ :: _ :: idle :: iowait :: _ -> idle +. iowait
                | _ :: _ :: _ :: idle :: _ -> idle
                | _ -> 0.
              in
              Some (idle, total)
          | [] -> None)
      | [] -> None)

let linux_cpu_usage () =
  let compute (pi, pt) (i, t) =
    if t <= pt then None else Some (max 0. (min 1. (1. -. ((i -. pi) /. (t -. pt)))))
  in
  match linux_cpu_snapshot () with
  | None -> None
  | Some cur -> (
      match !prev_cpu with
      | Some prev ->
          prev_cpu := Some cur;
          compute prev cur
      | None ->
          (* First call has no baseline: take a short second sample so the very
             first frame shows a real number instead of zero. *)
          Thread.delay 0.25;
          let cur2 = linux_cpu_snapshot () in
          prev_cpu := cur2;
          Option.bind cur2 (compute cur))

let cpu () =
  let usage =
    match Lazy.force platform with
    | Macos -> macos_cpu_usage ()
    | Linux -> linux_cpu_usage ()
    | Other -> None
  in
  match usage with
  | Some usage -> Some { usage; cores = cores (); model = cpu_model () }
  | None -> None

(* ---------- Memory ---------- *)

(* vm_stat reports pages, not bytes, and the page size only appears in its
   header. "Used" follows Activity Monitor: active + wired + compressed. *)
let macos_mem () =
  match (Proc.read_command "vm_stat", Proc.read_command_trim "sysctl -n hw.memsize") with
  | Some out, Some total -> (
      let total = Int64.of_string_opt total in
      let page_size =
        match Proc.slice_after ~needle:"page size of " out with
        | Some rest -> Option.value ~default:4096 (Proc.int_of_string_loose (List.hd (Proc.fields rest)))
        | None -> 4096
      in
      let pages label =
        List.find_map
          (fun l ->
            match Proc.after ~needle:label l with
            | Some i ->
                Proc.number_of_string
                  (String.sub l i (String.length l - i))
            | None -> None)
          (Proc.lines out)
        |> Option.value ~default:0.
      in
      let used_pages =
        pages "Pages active:" +. pages "Pages wired down:"
        +. pages "Pages occupied by compressor:"
      in
      match total with
      | Some total ->
          Some
            {
              used = Int64.of_float (used_pages *. float_of_int page_size);
              total;
            }
      | None -> None)
  | _ -> None

let linux_mem () =
  match Proc.read_file "/proc/meminfo" with
  | None -> None
  | Some s -> (
      let kb label =
        List.find_map
          (fun l ->
            match Proc.after ~needle:label l with
            | Some i ->
                Proc.number_of_string (String.sub l i (String.length l - i))
            | None -> None)
          (Proc.lines s)
      in
      match (kb "MemTotal:", kb "MemAvailable:") with
      | Some total, Some avail ->
          let to_bytes k = Int64.of_float (k *. 1024.) in
          Some { used = to_bytes (total -. avail); total = to_bytes total }
      | _ -> None)

let mem () =
  match Lazy.force platform with
  | Macos -> macos_mem ()
  | Linux | Other -> linux_mem ()

(* ---------- Disk ---------- *)

(* On APFS "/" is the sealed system snapshot and always reads near-empty; the
   volume the user actually fills is the data volume. *)
let disk_mount () =
  match Lazy.force platform with
  | Macos when Sys.file_exists "/System/Volumes/Data" -> "/System/Volumes/Data"
  | _ -> "/"

(* used/(used+avail) reproduces df's own capacity column, which is the figure
   worth showing: raw totals on APFS count space shared with other volumes. *)
let disk () =
  let mount = disk_mount () in
  match Proc.read_command (Printf.sprintf "df -Pk %s" (Filename.quote mount)) with
  | None -> None
  | Some out -> (
      match List.rev (Proc.lines out) with
      | last :: _ -> (
          let f = Proc.fields last in
          match (Proc.nth_opt f 2, Proc.nth_opt f 3) with
          | Some used, Some avail -> (
              match (float_of_string_opt used, float_of_string_opt avail) with
              | Some used, Some avail ->
                  let kb v = Int64.of_float (v *. 1024.) in
                  Some { used = kb used; total = kb (used +. avail); mount }
              | _ -> None)
          | _ -> None)
      | [] -> None)

(* ---------- Battery ---------- *)

let macos_battery () =
  match Proc.read_command "pmset -g batt" with
  | None -> None
  | Some out ->
      let plugged = Option.is_some (Proc.after ~needle:"'AC Power'" out) in
      let pct =
        List.find_map
          (fun l ->
            List.find_map
              (fun tok ->
                if String.length tok > 1 && String.contains tok '%' then
                  Proc.int_of_string_loose tok
                else None)
              (Proc.fields l))
          (Proc.lines out)
      in
      let charging =
        Option.is_some (Proc.after ~needle:"; charging" out)
        || Option.is_some (Proc.after ~needle:"; finishing charge" out)
      in
      Option.map (fun percent -> { percent; charging; plugged }) pct

let linux_battery () =
  let base = "/sys/class/power_supply" in
  try
    let entries = Sys.readdir base |> Array.to_list in
    let bat =
      List.find_opt
        (fun e -> String.length e >= 3 && String.sub e 0 3 = "BAT")
        (List.sort compare entries)
    in
    match bat with
    | None -> None
    | Some bat -> (
        let read name = Proc.read_file (Filename.concat (Filename.concat base bat) name) in
        match read "capacity" with
        | None -> None
        | Some cap -> (
            match int_of_string_opt (String.trim cap) with
            | None -> None
            | Some percent ->
                let status =
                  match read "status" with
                  | Some s -> String.trim s
                  | None -> ""
                in
                Some
                  {
                    percent;
                    charging = status = "Charging";
                    plugged = status <> "Discharging";
                  }))
  with _ -> None

let battery () =
  match Lazy.force platform with
  | Macos -> macos_battery ()
  | Linux | Other -> linux_battery ()

(* ---------- Uptime, load, identity ---------- *)

let uptime () =
  match Lazy.force platform with
  | Macos -> (
      match Proc.read_command_trim "sysctl -n kern.boottime" with
      | None -> 0
      | Some s -> (
          match Proc.slice_after ~needle:"sec = " s with
          | Some rest -> (
              match Proc.int_of_string_loose (List.hd (Proc.fields rest)) with
              | Some boot -> int_of_float (Unix.time ()) - boot
              | None -> 0)
          | None -> 0))
  | Linux | Other -> (
      match Proc.read_file "/proc/uptime" with
      | Some s -> (
          match Proc.fields s with
          | up :: _ -> (
              match float_of_string_opt up with
              | Some f -> int_of_float f
              | None -> 0)
          | [] -> 0)
      | None -> 0)

let load () =
  let parse l =
    let nums = List.filter_map Proc.number_of_string (Proc.fields l) in
    match nums with a :: b :: c :: _ -> (a, b, c) | _ -> (0., 0., 0.)
  in
  match Lazy.force platform with
  | Macos -> (
      match Proc.read_command_trim "sysctl -n vm.loadavg" with
      | Some s -> parse s
      | None -> (0., 0., 0.))
  | Linux | Other -> (
      match Proc.read_file "/proc/loadavg" with
      | Some s -> parse s
      | None -> (0., 0., 0.))

let host () = try Unix.gethostname () with _ -> "localhost"

let os_name () =
  match Lazy.force platform with
  | Macos ->
      let name =
        Option.value ~default:"macOS" (Proc.read_command_trim "sw_vers -productName")
      in
      let ver =
        Option.value ~default:"" (Proc.read_command_trim "sw_vers -productVersion")
      in
      String.trim (name ^ " " ^ ver)
  | Linux | Other -> (
      match Proc.read_file "/etc/os-release" with
      | Some s -> (
          match
            List.find_map (fun l -> Proc.slice_after ~needle:"PRETTY_NAME=" l) (Proc.lines s)
          with
          | Some v -> String.concat "" (String.split_on_char '"' v)
          | None -> "Linux")
      | None -> "Linux")

(* One full sample. Costs about a second on macOS because the CPU probe has to
   observe an interval, so callers run this off the render thread. *)
let collect () =
  {
    host = host ();
    os = os_name ();
    uptime = uptime ();
    load = load ();
    cpu = cpu ();
    mem = mem ();
    disk = disk ();
    battery = battery ();
  }
