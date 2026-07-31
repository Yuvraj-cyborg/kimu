(* User configuration, read from $XDG_CONFIG_HOME/kimu/config.json.

   Every field falls back to its default independently, so a config that sets
   only "location" is valid and a typo in one key never invalidates the rest of
   the file. *)

type t = {
  banner : string;  (** text rendered in the block font *)
  name : string option;  (** who to greet *)
  place : string option;  (** None means locate by IP *)
  units : Weather.units;
  theme : Theme.t;
  system_refresh : float;  (** seconds *)
  weather_refresh : float;
  show_seconds : bool;
}

let default =
  {
    banner = "KIMU";
    name = None;
    place = None;
    units = Weather.Celsius;
    theme = Theme.default;
    system_refresh = 3.;
    weather_refresh = 900.;
    show_seconds = false;
  }

let get j k = match j with `Assoc l -> List.assoc_opt k l | _ -> None

let str j k =
  match get j k with Some (`String s) when String.trim s <> "" -> Some (String.trim s) | _ -> None

let num j k =
  match get j k with
  | Some (`Float f) -> Some f
  | Some (`Int i) -> Some (float_of_int i)
  | _ -> None

let bool j k = match get j k with Some (`Bool b) -> Some b | _ -> None
let ( |? ) o d = Option.value ~default:d o

let of_json j =
  {
    banner = str j "banner" |? default.banner;
    name = str j "name";
    place = str j "location";
    units = (match str j "units" with Some u -> Weather.units_of_string u | None -> default.units);
    theme =
      (match str j "theme" with
      | Some t -> Option.value ~default:default.theme (Theme.find t)
      | None -> default.theme);
    (* Clamped: a zero or negative interval would spin the refresh thread, and
       hammering the weather API every second gets the user rate-limited. *)
    system_refresh = Float.max 0.5 (num j "system_refresh_seconds" |? default.system_refresh);
    weather_refresh = Float.max 60. (num j "weather_refresh_seconds" |? default.weather_refresh);
    show_seconds = bool j "show_seconds" |? default.show_seconds;
  }

(* An unreadable or malformed config yields defaults plus a warning the CLI can
   surface, rather than refusing to start. *)
let load () =
  match Proc.read_file (Paths.config_file ()) with
  | None -> (default, None)
  | Some s -> (
      match Yojson.Safe.from_string s with
      | j -> (of_json j, None)
      | exception _ ->
          (default, Some (Printf.sprintf "could not parse %s, using defaults" (Paths.config_file ()))))

let to_json c =
  `Assoc
    [
      ("banner", `String c.banner);
      ("name", match c.name with Some n -> `String n | None -> `Null);
      ("location", match c.place with Some p -> `String p | None -> `Null);
      ("units", `String (match c.units with Weather.Celsius -> "celsius" | Weather.Fahrenheit -> "fahrenheit"));
      ("theme", `String c.theme.Theme.name);
      ("system_refresh_seconds", `Float c.system_refresh);
      ("weather_refresh_seconds", `Float c.weather_refresh);
      ("show_seconds", `Bool c.show_seconds);
    ]

let write c = Paths.write_atomic (Paths.config_file ()) (Yojson.Safe.pretty_to_string (to_json c) ^ "\n")
