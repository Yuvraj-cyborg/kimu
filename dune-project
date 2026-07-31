(lang dune 3.23)

(name kimu)

(generate_opam_files true)

(source
 (uri git+https://codeberg.org/yuvich/Kimu.git))

(homepage https://codeberg.org/yuvich/Kimu)

(bug_reports https://codeberg.org/yuvich/Kimu/issues)

(authors "Yuvraj <yuvrajbiswalofficial@gmail.com>")

(maintainers "Yuvraj <yuvrajbiswalofficial@gmail.com>")

(license MIT)

(package
 (name kimu)
 (synopsis "A terminal homepage: weather, system health and notes at a glance")
 (description
  "Kimu is a small terminal dashboard that greets you like a homepage rather than a process monitor. It shows an ASCII banner, current weather for your location, a handful of system health gauges and your pinned notes, all in compact panels that fit a single screen.")
 (depends
  (ocaml
   (>= 5.1))
  (yojson
   (>= 2.0))
  (cmdliner
   (>= 1.2))
  threads)
 (tags
  (dashboard tui terminal weather system-monitor)))
