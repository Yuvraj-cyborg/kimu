# kimu

A terminal homepage. Not a process monitor — a place to land.

`kimu` opens on an ASCII banner, the weather where you are, a few system health
gauges and whatever notes you pinned. One screen, no scrolling, then you get on
with your day.

```
                            ██╗  ██╗██╗███╗   ███╗██╗   ██╗
                            ██║ ██╔╝██║████╗ ████║██║   ██║
                            █████╔╝ ██║██╔████╔██║██║   ██║
                            ██╔═██╗ ██║██║╚██╔╝██║██║   ██║
                            ██║  ██╗██║██║ ╚═╝ ██║╚██████╔╝
                            ╚═╝  ╚═╝╚═╝╚═╝     ╚═╝ ╚═════╝

                          good afternoon · Fri 31 Jul · 12:30

╭─ WEATHER ────────────────────╮ ╭─ SYSTEM ───────────────────╮ ╭─ INBOX ──────────────╮
│               29°C           │ │ cpu ███▎░░░░░░░░░░░░   20% │ │ 2 reply to the … now │
│     .--.      overcast       │ │ mem ██████████▉░░░░░   68% │ │ 1 renew the dom… now │
│  .-(    ).    feels 30°C     │ │ dsk ███████████████▊   99% │ │                      │
│ (___.__)__)   hi 30° lo 22°  │ │ bat █████▏░░░░░░░░░░   32% │ │                      │
│               54% · 23km/h   │ │ load 2.52 2.51 2.53        │ │                      │
╰─────── Bengaluru, Karnataka ─╯ ╰─────────────── up 25d 23h ─╯ ╰──────────── 2 notes ─╯

                              q quit   r refresh   t theme
```

That is verbatim `kimu --once --width 88` piped to a file. In a terminal it is
also in colour: the banner sweeps a gradient across its width, and the weather
art is painted per character rather than tinted as a whole — a grey cloud with
blue rain under it, white snow, yellow bolts. Colour also separates a gauge's
fill from its track, so the bar becomes one continuous run of solid blocks; the
`░` above is what you get when there is no colour to do that job.

## Install

Needs OCaml 5.1 or newer, dune, and `curl` on `PATH`.

```sh
git clone https://codeberg.org/yuvich/Kimu.git
cd Kimu
opam install . --deps-only          # yojson, cmdliner
dune build --profile release
dune install --profile release      # puts `kimu` in your opam switch's bin
```

`dune install` is the equivalent of `cargo install --path .`: it drops the
binary in the current opam switch's `bin`, which is already on your `PATH` if
you have run `eval $(opam env)`. Check it landed with `which kimu`.

To install somewhere independent of the opam switch — so it survives
`opam switch remove` — give it a prefix:

```sh
dune install --profile release --prefix ~/.local   # needs ~/.local/bin on PATH
```

Upgrading is `git pull && dune build --profile release && dune install --profile
release`. Removing it is `dune uninstall` (with the same `--prefix`, if you used
one).

Without installing at all, `dune exec kimu -- --once` runs it from the source
tree.

## Usage

```sh
kimu                                  # the live dashboard
kimu --once                           # print one frame and exit
kimu --place Oslo --units fahrenheit  # override settings for one run
kimu --theme nord
```

Keys, while it is running:

| key | does |
| --- | --- |
| `q` | quit |
| `r` | force a refresh of weather and metrics |
| `t` | cycle themes |

Redirected output degrades to a single frame automatically, so `kimu > today.txt`
and dropping `kimu --once` in a shell startup file both do the sensible thing
without a flag.

### Notes

The inbox panel reads from a small store you edit from any shell. A note added
in one terminal shows up on the next refresh of a dashboard already running in
another.

```sh
kimu note add renew the domain before it lapses
kimu note list
kimu note rm 2
kimu note clear
```

### Configuration

```sh
kimu config init    # write a starting config
kimu config path    # where it lives
kimu config show    # what is actually in effect
```

Settings live in `$XDG_CONFIG_HOME/kimu/config.json`, falling back to
`~/.config/kimu/config.json`. Set `KIMU_CONFIG_DIR` to put it somewhere else.

```json
{
  "banner": "KIMU",
  "name": "Yuvraj",
  "location": "Bengaluru",
  "units": "celsius",
  "theme": "mocha",
  "system_refresh_seconds": 3,
  "weather_refresh_seconds": 900,
  "show_seconds": false
}
```

Every key is optional and falls back on its own, so a file containing just
`{"location": "Oslo"}` is valid. `location` may be omitted entirely, in which
case kimu locates you by IP. Themes are `mocha`, `nord`, `gruvbox` and `mono`.
`banner` is drawn from a block font covering A–Z, 0–9 and some punctuation, so
it can say anything you like.

## How it works

Weather comes from [Open-Meteo](https://open-meteo.com), which needs no API key.
Metrics come from shell probes and `/proc` rather than C stubs, which keeps the
build pure OCaml: three libraries (`yojson`, `cmdliner`, `threads`) and `curl`.

Collection is slow and uneven — a CPU sample has to observe a one-second
interval and a weather fetch crosses the network — so both run on background
threads and publish into shared state. The render loop only reads that state,
which is why the clock keeps ticking and keys stay responsive while a fetch is
in flight.

The layout measures in display columns rather than bytes, so panels stay aligned
in the presence of CJK place names, box-drawing glyphs and inline colour codes.
The grid reflows at two breakpoints: three columns when there is room, weather
and system side by side with a full-width inbox beneath when there is not, and a
single stack on a narrow terminal. On a short terminal the block banner collapses
to one line rather than pushing panels off screen.

Each metric degrades on its own. No battery, an unreadable `/proc`, a failed
geolocation — you lose that one gauge or panel, and it says so, rather than
taking the screen down.

### Platform support

macOS and Linux. macOS reads `sysctl`, `vm_stat`, `iostat`, `df` and `pmset`;
Linux reads `/proc`, `/sys` and `df`. On APFS the data volume is measured rather
than `/`, which is a sealed snapshot and always reads near-empty.

## Development

```sh
dune build
dune test
```

The test suite checks the things that break quietly: every font and weather
glyph for internal width consistency, and every line of every rendered frame for
exact width, across thirteen terminal widths, seven data states (including
loading, failed and empty) and all three colour modes. A one-column drift there
is a visibly broken border.

## Repository

Development happens on [Codeberg](https://codeberg.org/yuvich/Kimu); the
[GitHub repo](https://github.com/Yuvraj-cyborg/kimu) is a mirror. Issues and
patches are welcome at either.

## License

MIT — see [LICENSE](LICENSE).
