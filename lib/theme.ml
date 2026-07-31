(* Named colour palettes.

   Panels ask for semantic colours ("crit", "muted") rather than literal RGB,
   so swapping the palette restyles the whole dashboard. *)

type t = {
  name : string;
  accent : Ansi.color;  (** banner, headline figures *)
  accent_alt : Ansi.color;  (** secondary highlight *)
  text : Ansi.color;
  muted : Ansi.color;  (** labels, units, footers *)
  border : Ansi.color;
  title : Ansi.color;  (** panel titles *)
  good : Ansi.color;
  warn : Ansi.color;
  crit : Ansi.color;
  track : Ansi.color;  (** unfilled portion of a gauge *)
}

let mocha =
  {
    name = "mocha";
    accent = Ansi.Rgb (203, 166, 247);
    accent_alt = Ansi.Rgb (250, 179, 135);
    text = Ansi.Rgb (205, 214, 244);
    muted = Ansi.Rgb (127, 132, 156);
    border = Ansi.Rgb (69, 71, 90);
    title = Ansi.Rgb (137, 180, 250);
    good = Ansi.Rgb (166, 227, 161);
    warn = Ansi.Rgb (249, 226, 175);
    crit = Ansi.Rgb (243, 139, 168);
    track = Ansi.Rgb (49, 50, 68);
  }

let nord =
  {
    name = "nord";
    accent = Ansi.Rgb (136, 192, 208);
    accent_alt = Ansi.Rgb (129, 161, 193);
    text = Ansi.Rgb (216, 222, 233);
    muted = Ansi.Rgb (118, 128, 144);
    border = Ansi.Rgb (67, 76, 94);
    title = Ansi.Rgb (143, 188, 187);
    good = Ansi.Rgb (163, 190, 140);
    warn = Ansi.Rgb (235, 203, 139);
    crit = Ansi.Rgb (191, 97, 106);
    track = Ansi.Rgb (59, 66, 82);
  }

let gruvbox =
  {
    name = "gruvbox";
    accent = Ansi.Rgb (250, 189, 47);
    accent_alt = Ansi.Rgb (254, 128, 25);
    text = Ansi.Rgb (235, 219, 178);
    muted = Ansi.Rgb (146, 131, 116);
    border = Ansi.Rgb (80, 73, 69);
    title = Ansi.Rgb (131, 165, 152);
    good = Ansi.Rgb (184, 187, 38);
    warn = Ansi.Rgb (250, 189, 47);
    crit = Ansi.Rgb (251, 73, 52);
    track = Ansi.Rgb (60, 56, 54);
  }

let mono =
  {
    name = "mono";
    accent = Ansi.Rgb (235, 235, 235);
    accent_alt = Ansi.Rgb (200, 200, 200);
    text = Ansi.Rgb (220, 220, 220);
    muted = Ansi.Rgb (130, 130, 130);
    border = Ansi.Rgb (90, 90, 90);
    title = Ansi.Rgb (245, 245, 245);
    good = Ansi.Rgb (220, 220, 220);
    warn = Ansi.Rgb (180, 180, 180);
    crit = Ansi.Rgb (250, 250, 250);
    track = Ansi.Rgb (60, 60, 60);
  }

let all = [ mocha; nord; gruvbox; mono ]
let default = mocha
let names = List.map (fun t -> t.name) all

let find name =
  let name = String.lowercase_ascii (String.trim name) in
  List.find_opt (fun t -> t.name = name) all

(* Usage gauges read "more is worse". Battery and free-space callers invert the
   ratio before asking. *)
let level t ratio =
  if ratio >= 0.90 then t.crit else if ratio >= 0.70 then t.warn else t.good
