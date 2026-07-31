(* Compact human-readable formatting for numbers that have to fit in a panel. *)

let units = [| "B"; "K"; "M"; "G"; "T"; "P" |]

(* Scale to the largest unit that keeps the number under 1024, then show just
   enough precision to stay under four characters plus the unit. *)
let bytes b =
  let v = Int64.to_float b in
  let neg = v < 0. in
  let v = Float.abs v in
  let rec go v i = if v >= 1024. && i < Array.length units - 1 then go (v /. 1024.) (i + 1) else (v, i) in
  let v, i = go v 0 in
  let s =
    if i = 0 then Printf.sprintf "%.0f%s" v units.(i)
    else if v >= 10. then Printf.sprintf "%.0f%s" v units.(i)
    else Printf.sprintf "%.1f%s" v units.(i)
  in
  if neg then "-" ^ s else s

let duration secs =
  let secs = max 0 secs in
  let d = secs / 86400 in
  let h = secs mod 86400 / 3600 in
  let m = secs mod 3600 / 60 in
  if d > 0 then Printf.sprintf "%dd %dh" d h
  else if h > 0 then Printf.sprintf "%dh %dm" h m
  else Printf.sprintf "%dm" m

let percent r = Printf.sprintf "%d%%" (int_of_float (Float.round (r *. 100.)))

(* Coarse relative age, kept to three or four characters so it can sit in the
   right margin of a narrow notes panel. *)
let ago ~now t =
  let d = int_of_float (now -. t) in
  if d < 60 then "now"
  else if d < 3600 then Printf.sprintf "%dm" (d / 60)
  else if d < 86400 then Printf.sprintf "%dh" (d / 3600)
  else Printf.sprintf "%dd" (d / 86400)

let months =
  [| "Jan"; "Feb"; "Mar"; "Apr"; "May"; "Jun"; "Jul"; "Aug"; "Sep"; "Oct"; "Nov"; "Dec" |]

let days = [| "Sun"; "Mon"; "Tue"; "Wed"; "Thu"; "Fri"; "Sat" |]

let date_line (tm : Unix.tm) =
  Printf.sprintf "%s %d %s" days.(tm.tm_wday) tm.tm_mday months.(tm.tm_mon)

let clock (tm : Unix.tm) = Printf.sprintf "%02d:%02d" tm.tm_hour tm.tm_min

let clock_secs (tm : Unix.tm) =
  Printf.sprintf "%02d:%02d:%02d" tm.tm_hour tm.tm_min tm.tm_sec

(* "good morning" style greeting, keyed off the hour. *)
let greeting (tm : Unix.tm) =
  if tm.tm_hour < 5 then "still up"
  else if tm.tm_hour < 12 then "good morning"
  else if tm.tm_hour < 17 then "good afternoon"
  else if tm.tm_hour < 22 then "good evening"
  else "good night"
