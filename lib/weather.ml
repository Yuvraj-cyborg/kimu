(* Current conditions from Open-Meteo, which needs no API key.

   HTTP goes through curl rather than an OCaml HTTP stack: it keeps the
   dependency list to three pure-OCaml libraries and curl is present on every
   machine this runs on. Failures come back as [Error msg] so the panel can say
   what went wrong instead of silently showing nothing. *)

type units = Celsius | Fahrenheit

let temp_unit = function Celsius -> "°C" | Fahrenheit -> "°F"
let wind_unit = function Celsius -> "km/h" | Fahrenheit -> "mph"

let units_of_string s =
  match String.lowercase_ascii (String.trim s) with
  | "f" | "fahrenheit" | "imperial" | "us" -> Fahrenheit
  | _ -> Celsius

type location = { name : string; region : string; lat : float; lon : float }

type t = {
  location : location;
  temp : float;
  feels_like : float;
  humidity : int;
  wind : float;
  code : int;
  is_day : bool;
  high : float;
  low : float;
  units : units;
}

let label l = if l.region = "" || l.region = l.name then l.name else l.name ^ ", " ^ l.region

(* ---------- WMO weather codes ---------- *)

(* Open-Meteo reports WMO code 4677. The nine sky states are what the art is
   drawn for; the text carries the finer distinctions. *)
let describe = function
  | 0 -> "clear sky"
  | 1 -> "mainly clear"
  | 2 -> "partly cloudy"
  | 3 -> "overcast"
  | 45 -> "fog"
  | 48 -> "rime fog"
  | 51 -> "light drizzle"
  | 53 -> "drizzle"
  | 55 -> "dense drizzle"
  | 56 | 57 -> "freezing drizzle"
  | 61 -> "light rain"
  | 63 -> "rain"
  | 65 -> "heavy rain"
  | 66 | 67 -> "freezing rain"
  | 71 -> "light snow"
  | 73 -> "snow"
  | 75 -> "heavy snow"
  | 77 -> "snow grains"
  | 80 -> "light showers"
  | 81 -> "showers"
  | 82 -> "violent showers"
  | 85 -> "snow showers"
  | 86 -> "heavy snow showers"
  | 95 -> "thunderstorm"
  | 96 | 99 -> "thunderstorm, hail"
  | _ -> "unknown"

let sky_of_code = function
  | 0 | 1 -> Art.Clear
  | 2 -> Art.PartlyCloudy
  | 3 -> Art.Cloudy
  | 45 | 48 -> Art.Fog
  | 51 | 53 | 55 | 56 | 57 -> Art.Drizzle
  | 61 | 63 | 65 | 66 | 67 | 80 | 81 | 82 -> Art.Rain
  | 71 | 73 | 75 | 77 | 85 | 86 -> Art.Snow
  | 95 | 96 | 99 -> Art.Thunder
  | _ -> Art.Unknown

(* ---------- HTTP and JSON helpers ---------- *)

let timeout = ref 8

let urlencode s =
  let buf = Buffer.create (String.length s * 3) in
  String.iter
    (fun c ->
      if
        (c >= 'A' && c <= 'Z')
        || (c >= 'a' && c <= 'z')
        || (c >= '0' && c <= '9')
        || c = '-' || c = '_' || c = '.' || c = '~'
      then Buffer.add_char buf c
      else Buffer.add_string buf (Printf.sprintf "%%%02X" (Char.code c)))
    s;
  Buffer.contents buf

(* --fail turns an HTTP error status into a non-zero exit, which Proc reports
   as None rather than handing back an error page to parse as JSON. *)
let http_get url =
  Proc.read_command
    (Printf.sprintf "curl -sS --fail --max-time %d %s" !timeout (Filename.quote url))

let json_of url =
  match http_get url with
  | None -> None
  | Some body -> ( try Some (Yojson.Safe.from_string body) with _ -> None)

let member k = function
  | `Assoc l -> ( match List.assoc_opt k l with Some v -> v | None -> `Null)
  | _ -> `Null

let ( /! ) j k = member k j

let to_float = function
  | `Float f -> Some f
  | `Int i -> Some (float_of_int i)
  | `Intlit s -> float_of_string_opt s
  | `String s -> float_of_string_opt s
  | _ -> None

let to_int j = match to_float j with Some f -> Some (int_of_float f) | None -> None

let to_str = function `String s -> Some s | _ -> None

let index n = function
  | `List l -> ( match List.nth_opt l n with Some v -> v | None -> `Null)
  | _ -> `Null

(* ---------- Locating the user ---------- *)

(* Three providers, tried in order: each is free but rate-limited, so a single
   provider is not dependable enough to be the only path to a location. *)
let ip_providers =
  [
    ( "https://ipwho.is/",
      fun j ->
        match (to_float (j /! "latitude"), to_float (j /! "longitude")) with
        | Some lat, Some lon ->
            Some
              {
                name = Option.value ~default:"here" (to_str (j /! "city"));
                region = Option.value ~default:"" (to_str (j /! "region"));
                lat;
                lon;
              }
        | _ -> None );
    ( "http://ip-api.com/json/?fields=status,city,regionName,country,lat,lon",
      fun j ->
        match (to_float (j /! "lat"), to_float (j /! "lon")) with
        | Some lat, Some lon ->
            Some
              {
                name = Option.value ~default:"here" (to_str (j /! "city"));
                region = Option.value ~default:"" (to_str (j /! "regionName"));
                lat;
                lon;
              }
        | _ -> None );
    ( "https://ipinfo.io/json",
      fun j ->
        match to_str (j /! "loc") with
        | Some loc -> (
            match String.split_on_char ',' loc with
            | [ lat; lon ] -> (
                match (float_of_string_opt lat, float_of_string_opt lon) with
                | Some lat, Some lon ->
                    Some
                      {
                        name = Option.value ~default:"here" (to_str (j /! "city"));
                        region = Option.value ~default:"" (to_str (j /! "region"));
                        lat;
                        lon;
                      }
                | _ -> None)
            | _ -> None)
        | None -> None );
  ]

let geolocate () =
  List.fold_left
    (fun acc (url, parse) ->
      match acc with
      | Some _ -> acc
      | None -> ( match json_of url with Some j -> parse j | None -> None))
    None ip_providers

(* Turn a place name from the config into coordinates. *)
let geocode place =
  let url =
    Printf.sprintf
      "https://geocoding-api.open-meteo.com/v1/search?name=%s&count=1&language=en&format=json"
      (urlencode place)
  in
  match json_of url with
  | None -> None
  | Some j -> (
      let r = index 0 (j /! "results") in
      match (to_float (r /! "latitude"), to_float (r /! "longitude")) with
      | Some lat, Some lon ->
          Some
            {
              name = Option.value ~default:place (to_str (r /! "name"));
              region =
                (match to_str (r /! "admin1") with
                | Some a -> a
                | None -> Option.value ~default:"" (to_str (r /! "country")));
              lat;
              lon;
            }
      | _ -> None)

let resolve place =
  match place with
  | Some p when String.trim p <> "" -> (
      match geocode p with
      | Some l -> Ok l
      | None -> Error (Printf.sprintf "no such place: %s" p))
  | _ -> (
      match geolocate () with
      | Some l -> Ok l
      | None -> Error "could not determine location")

(* ---------- Forecast ---------- *)

let forecast_url (l : location) units =
  let unit_params =
    match units with
    | Celsius -> ""
    | Fahrenheit -> "&temperature_unit=fahrenheit&wind_speed_unit=mph"
  in
  Printf.sprintf
    "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1%s"
    l.lat l.lon unit_params

let fetch ?place ?(units = Celsius) () =
  match resolve place with
  | Error e -> Error e
  | Ok location -> (
      match json_of (forecast_url location units) with
      | None -> Error "weather service unreachable"
      | Some j -> (
          let cur = j /! "current" and daily = j /! "daily" in
          match (to_float (cur /! "temperature_2m"), to_int (cur /! "weather_code")) with
          | Some temp, Some code ->
              let day v = Option.value ~default:temp (to_float (index 0 (daily /! v))) in
              Ok
                {
                  location;
                  temp;
                  feels_like =
                    Option.value ~default:temp (to_float (cur /! "apparent_temperature"));
                  humidity =
                    Option.value ~default:0 (to_int (cur /! "relative_humidity_2m"));
                  wind = Option.value ~default:0. (to_float (cur /! "wind_speed_10m"));
                  code;
                  is_day = Option.value ~default:1 (to_int (cur /! "is_day")) <> 0;
                  high = day "temperature_2m_max";
                  low = day "temperature_2m_min";
                  units;
                }
          | _ -> Error "unexpected forecast response"))

(* Rounding a small negative temperature yields IEEE negative zero, which
   prints as "-0". Normalise it so a freezing day reads "0°C". *)
let temp_string w v =
  let r = Float.round v in
  let r = if r = 0. then 0. else r in
  Printf.sprintf "%.0f%s" r (temp_unit w.units)

(* Degrees without the scale letter, for the high/low pair where the headline
   temperature directly above has already established the units. *)
let temp_deg _w v =
  let r = Float.round v in
  let r = if r = 0. then 0. else r in
  Printf.sprintf "%.0f°" r
let sky w = sky_of_code w.code
let summary w = describe w.code
