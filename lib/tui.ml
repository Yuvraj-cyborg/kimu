(* The live dashboard: alternate screen, raw input, background refresh.

   Collection is slow and uneven — a CPU sample observes a one-second interval
   and a weather fetch crosses the network — so both run on their own threads
   and publish into shared state. The render loop only ever reads that state,
   which keeps the UI responsive and the clock ticking while a fetch is in
   flight. *)

type shared = {
  lock : Mutex.t;
  mutable config : Config.t;
  mutable sys : Sysinfo.t option;
  mutable weather : (Weather.t, string) result option;
  mutable notes : Notes.note list;
  mutable status : string option;  (** transient message shown over the key hints *)
  mutable status_until : float;
  mutable quit : bool;
  mutable want_sys : bool;
  mutable want_weather : bool;
}

let with_lock sh f =
  Mutex.lock sh.lock;
  Fun.protect ~finally:(fun () -> Mutex.unlock sh.lock) f

let set_status sh ?(secs = 3.) msg =
  with_lock sh (fun () ->
      sh.status <- Some msg;
      sh.status_until <- Unix.gettimeofday () +. secs)

(* ---------- terminal ---------- *)

let fallback_size = (100, 30)

(* OCaml's Unix does not expose TIOCGWINSZ, so the size comes from stty. It is
   polled rather than driven by SIGWINCH because Sys has no sigwinch constant
   and hardcoding a signal number is worse than one cheap probe per second. *)
let query_size () =
  match Proc.read_command_trim "stty size < /dev/tty" with
  | Some s -> (
      match List.filter_map int_of_string_opt (Proc.fields s) with
      | [ rows; cols ] when rows > 0 && cols > 0 -> (cols, rows)
      | _ -> fallback_size)
  | None -> fallback_size

let saved_termios = ref None

let enter_raw_mode () =
  try
    let orig = Unix.tcgetattr Unix.stdin in
    saved_termios := Some orig;
    let raw =
      { orig with Unix.c_icanon = false; c_echo = false; c_vmin = 0; c_vtime = 0 }
    in
    Unix.tcsetattr Unix.stdin Unix.TCSANOW raw
  with _ -> ()

let restore_terminal () =
  (match !saved_termios with
  | Some orig -> ( try Unix.tcsetattr Unix.stdin Unix.TCSANOW orig with _ -> ())
  | None -> ());
  saved_termios := None;
  print_string (Ansi.cursor_show ^ Ansi.alt_screen_leave);
  flush stdout

(* ---------- refresh threads ---------- *)

(* Sleep out the interval in short steps so a keypress-triggered refresh is
   picked up promptly and quitting does not have to wait out a 15-minute
   weather interval. *)
let wait_until sh deadline want =
  let rec go () =
    if sh.quit || Unix.gettimeofday () >= deadline then ()
    else if with_lock sh want then ()
    else begin
      Thread.delay 0.1;
      go ()
    end
  in
  go ()

let sys_loop sh =
  while not sh.quit do
    let s = Sysinfo.collect () in
    let notes = Notes.load () in
    with_lock sh (fun () ->
        sh.sys <- Some s;
        sh.notes <- notes;
        sh.want_sys <- false);
    let interval = with_lock sh (fun () -> sh.config.Config.system_refresh) in
    wait_until sh (Unix.gettimeofday () +. interval) (fun () -> sh.want_sys)
  done

let weather_loop sh =
  while not sh.quit do
    let config = with_lock sh (fun () -> sh.config) in
    let w = Weather.fetch ?place:config.Config.place ~units:config.Config.units () in
    with_lock sh (fun () ->
        sh.weather <- Some w;
        sh.want_weather <- false);
    (* A failed fetch retries sooner than the configured interval, so a laptop
       that just came back online does not sit on a stale error for 15 minutes. *)
    let interval =
      match w with
      | Ok _ -> config.Config.weather_refresh
      | Error _ -> Float.min config.Config.weather_refresh 60.
    in
    wait_until sh (Unix.gettimeofday () +. interval) (fun () -> sh.want_weather)
  done

(* ---------- input ---------- *)

type key = Quit | Refresh | CycleTheme | Ignore

let classify = function
  | 'q' | 'Q' | '\003' (* ctrl-c, if the terminal delivers it as a byte *) -> Quit
  | 'r' | 'R' -> Refresh
  | 't' | 'T' -> CycleTheme
  | _ -> Ignore

let ready timeout =
  match Unix.select [ Unix.stdin ] [] [] timeout with
  | [ _ ], _, _ -> true
  | _ -> false
  | exception _ -> false

let read_byte () =
  let b = Bytes.create 1 in
  match Unix.read Unix.stdin b 0 1 with
  | 1 -> Some (Bytes.get b 0)
  | _ -> None
  | exception _ -> None

(* Blocks for at most [timeout], which is what paces the render loop. An escape
   byte is the start of a cursor-key sequence, so the rest of the sequence is
   drained and the whole thing ignored: otherwise pressing an arrow key would
   read as Esc and quit. *)
let read_key timeout =
  if not (ready timeout) then Ignore
  else
    match read_byte () with
    | None -> Ignore
    | Some '\027' ->
        while ready 0. do
          ignore (read_byte ())
        done;
        Ignore
    | Some c -> classify c

let next_theme (t : Theme.t) =
  let rec go = function
    | a :: (b :: _ as rest) -> if a.Theme.name = t.Theme.name then b else go rest
    | [ _ ] | [] -> List.hd Theme.all
  in
  go Theme.all

(* ---------- rendering ---------- *)

let snapshot sh =
  let now = Unix.gettimeofday () in
  with_lock sh (fun () ->
      {
        Dashboard.config = sh.config;
        sys = sh.sys;
        weather = sh.weather;
        notes = sh.notes;
        now = Unix.time ();
        (* Until the first samples land, say so; after that show whatever
           transient message is still within its window. *)
        status =
          (if sh.sys = None || sh.weather = None then Some "gathering…"
           else if now < sh.status_until then sh.status
           else None);
      })

(* Repaint in place: home the cursor, clear each line as it is rewritten, then
   erase whatever the previous frame left below. Clearing the whole screen
   first would flicker. *)
let draw sh (width, height) =
  let state = snapshot sh in
  let frame = Dashboard.render ~width ~height state in
  let lines = frame.Block.lines in
  let top = max 0 ((height - List.length lines) / 2) in
  let buf = Buffer.create 16384 in
  Buffer.add_string buf Ansi.home;
  for _ = 1 to top do
    Buffer.add_string buf "\027[K\r\n"
  done;
  List.iteri
    (fun i line ->
      if i > 0 then Buffer.add_string buf "\r\n";
      Buffer.add_string buf line;
      Buffer.add_string buf "\027[K")
    lines;
  Buffer.add_string buf Ansi.clear_below;
  print_string (Buffer.contents buf);
  flush stdout

let run config =
  let sh =
    {
      lock = Mutex.create ();
      config;
      sys = None;
      weather = None;
      notes = Notes.load ();
      status = None;
      status_until = 0.;
      quit = false;
      want_sys = false;
      want_weather = false;
    }
  in
  Ansi.set_mode (Ansi.detect ~isatty:(Unix.isatty Unix.stdout) ());
  enter_raw_mode ();
  print_string (Ansi.alt_screen_enter ^ Ansi.cursor_hide ^ Ansi.clear_screen);
  flush stdout;
  (* Restore the terminal however we leave. SIGINT is handled rather than left
     to the default action because the default kills the process outright,
     abandoning the terminal in raw mode with a hidden cursor. *)
  at_exit restore_terminal;
  List.iter
    (fun s -> try Sys.set_signal s (Sys.Signal_handle (fun _ -> sh.quit <- true)) with _ -> ())
    [ Sys.sigint; Sys.sigterm; Sys.sighup ];
  ignore (Thread.create sys_loop sh);
  ignore (Thread.create weather_loop sh);
  (* The refresh threads are deliberately not joined on the way out: one may be
     parked in a curl call for the length of its timeout, and the user pressing
     q should not wait for that. Returning from here ends the process. *)
  Fun.protect
    ~finally:(fun () ->
      sh.quit <- true;
      restore_terminal ())
    (fun () ->
      let size = ref (query_size ()) in
      let last_size_check = ref (Unix.gettimeofday ()) in
      while not sh.quit do
        let now = Unix.gettimeofday () in
        if now -. !last_size_check > 1. then begin
          size := query_size ();
          last_size_check := now
        end;
        draw sh !size;
        match read_key 0.25 with
        | Quit -> sh.quit <- true
        | Refresh ->
            with_lock sh (fun () ->
                sh.want_sys <- true;
                sh.want_weather <- true);
            set_status sh "refreshing…"
        | CycleTheme ->
            let name =
              with_lock sh (fun () ->
                  let t = next_theme sh.config.Config.theme in
                  sh.config <- { sh.config with Config.theme = t };
                  t.Theme.name)
            in
            set_status sh ("theme: " ^ name)
        | Ignore -> ()
      done)

(* ---------- one-shot ---------- *)

(* Print a single frame and exit, for shell startup files and piping. The two
   slow collectors overlap, so this costs about as long as the slower of them
   rather than their sum. *)
let render_once ?width config =
  Ansi.set_mode (Ansi.detect ~isatty:(Unix.isatty Unix.stdout) ());
  let weather = ref None in
  let t =
    Thread.create
      (fun () ->
        weather := Some (Weather.fetch ?place:config.Config.place ~units:config.Config.units ()))
      ()
  in
  let sys = Sysinfo.collect () in
  Thread.join t;
  let width =
    match width with
    | Some w -> w
    | None -> if Unix.isatty Unix.stdout then fst (query_size ()) else fst fallback_size
  in
  let state =
    {
      Dashboard.config;
      sys = Some sys;
      weather = !weather;
      notes = Notes.load ();
      now = Unix.time ();
      status = None;
    }
  in
  (* A one-shot frame is never height-constrained: it scrolls rather than
     clipping, so the banner always gets to render. *)
  print_endline (Dashboard.to_string ~width ~height:1000 state)
