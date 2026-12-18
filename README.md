# clockwise-esphome

ESPHome firmware for [Clockwise](https://github.com/jnthas/clockwise), an
ESP32 HUB75 64x64 LED matrix wall clock.

## Documentation

- [`docs/architecture.md`](docs/architecture.md) — runtime architecture and
  design decisions (script VM, littlefs partition, PlatformIO deps, API).
- [`docs/web-panel.md`](docs/web-panel.md) — standalone local HTTP control panel
  (endpoints, littlefs-backed UI, persistence, memory footprint).
- [`docs/live-preview.md`](docs/live-preview.md) — live Berry-in-the-browser
  preview on the GitHub Pages gallery (WASM runtime, files, when to rebuild).
- [`docs/migrating-a-clockface.md`](docs/migrating-a-clockface.md) — how to
  create a new clockface as a Berry script (and migrate legacy C++ faces).

## Setup

```bash
cp secrets.example.yaml secrets.yaml
# edit secrets.yaml with your own values (never commit it)
```

## Build

Run from this directory:

```bash
uv run esphome compile clockwise.yaml
uv run esphome upload clockwise.yaml
uv run esphome logs clockwise.yaml
```

## Dependencies

Third-party libraries are fetched by PlatformIO (`lib_deps`, registered by
`components/clockwise/__init__.py` via `cg.add_library()`); only project-local
shared libraries remain under `lib/` (`cw-gfx-engine`, `cw-commons`).

| Library | Source | Notes |
|---|---|---|
| Berry | pinned git commit `10dea6a6d1551b141c4de7e18c5593034c7b1e2b` | Builds in pure C with `BE_USE_PRECOMPILED_OBJECT=0`; config/glue in `components/clockwise/berry_conf.h` and `berry_glue.c` |
| littlefs | PlatformIO registry `anurag3301/littlefs@2.11.6` | Builds silently with `-DLFS_NO_DEBUG/WARN/ERROR/ASSERT` |

Prefer a PlatformIO registry package, or a pinned git URL when none fits, over
vendoring third-party source into this repo. Keep any required local config or
port glue minimal in `components/clockwise/`.

## Flash layout

4 MB flash (`partitions.csv`):

| Partition | Size | Use |
|---|---|---|
| `app0` / `app1` | 1.5 MB each | OTA firmware slots |
| `nvs` | 64 KB | ESPHome preferences |
| `scripts` | 896 KB | littlefs: Berry clockface scripts (`*.be`) and `/web/index.html` |

Changing the partition table requires a one-time USB flash (OTA updates only
replace the app slot).

## Local web control panel (standalone)

By default the firmware serves a mobile-first control panel at
`http://matrix-display.local/` (or the device IP) from its own minimal HTTP
server — no Home Assistant required. The page source is
[`web/index.html`](web/index.html); it is seeded into littlefs at
`/web/index.html` on boot when missing and served in chunks, so UI edits do not
need a firmware rebuild once uploaded to littlefs.

The panel is centered on switching clockfaces by tapping a large name list,
with brightness, rotation, date/time settings (24h/12h format and timezone
presets or custom POSIX TZ), notifications, `.be` script upload (streaming with
progress), live status (active face, time sync, heap, IP), and restart in
secondary cards. See [`docs/web-panel.md`](docs/web-panel.md) for endpoints and
design notes. The ESPHome API remains enabled by default and mirrors the same
state; NVS persists active face, brightness, rotation, interval, time format,
and timezone override.

## Script clockfaces (Berry)

**New clockfaces are written in [Berry](https://github.com/berry-lang/berry)** and
stored on the `scripts` littlefs partition as `<name>.be` files (see
`docs/migrating-a-clockface.md`). Compiled C++ faces remain only for the legacy
faces still registered in `clockwise.yaml`. On boot every
`*.be` file found in the filesystem root is registered as a clockface (face
name is derived from the filename: `matrix.be` → `Matrix`, `my_house.be` →
`My house`). Built-in scripts from `scripts/` in this repo are seeded into
littlefs on first boot if missing (existing files are never overwritten).

### Script contract

```berry
# optional, called once when the face is activated
def setup()
end

# required, called every frame (~30 fps); must redraw the frame
def update()
end
```

A complete example is `scripts/glyphrain.be`. `scripts/plumber.be` embeds its
sprites as rectangle runs so the script only uses the built-in
`cw_fill_rect`/`cw_text` primitives. `scripts/house.be` is
the Berry port of the legacy `cw-cf-house` procedural landscape (time-of-day
sky palette, sun/moon arc, clouds, mountains, lake, house, and ambient
life such as birds, duck, shooting stars and rain).

### Native API (`cw_*` global functions)

| Function | Description |
|---|---|
| `cw_clear(color)` | Fill whole screen (RGB565) |
| `cw_pixel(x, y, color)` | Draw a pixel |
| `cw_fill_rect(x, y, w, h, color)` | Filled rectangle |
| `cw_frame_rect(x, y, w, h, color)` | Rectangle outline |
| `cw_line(x0, y0, x1, y1, color)` | Line |
| `cw_circle(x, y, r, color)` | Circle outline |
| `cw_fill_circle(x, y, r, color)` | Filled circle |
| `cw_text(x, y, text, color, size [, bg])` | Text on built-in 5x7 font |
| `cw_text_width(text, size)` | Pixel width of text |
| `cw_text_centered(y, text, color, size [, bg])` | Text horizontally centred on the panel |
| `cw_draw_rle(x, y, runs [, color])` | Draw rectangle-run sprites; with `color` runs are 4-int `[dx,dy,w,h]` blocks, without it 5-int `[dx,dy,w,h,color]` blocks |
| `cw_width()`, `cw_height()` | Display size (64x64) |
| `cw_safe_height()` | Height above the bottom notification strip (54 on 64x64); keep critical info at `y < cw_safe_height()` |
| `cw_millis()` | Milliseconds since boot |
| `cw_hour()`, `cw_minute()`, `cw_second()` | Current time; `cw_hour()` is the display hour (0..23 in 24h mode, 1..12 in 12h mode) |
| `cw_hour24()` | Always-24h hour (0..23), for day/night or math |
| `cw_is_24h()`, `cw_is_pm()` | Current format flag / whether the hour is PM |
| `cw_clock_text([sep] [, with_seconds])` | Formatted current time (`"HH:MM"`, custom separator, optional seconds), honouring the 24h/12h setting |
| `cw_ampm()` | `"AM"`/`"PM"` in 12h mode, empty string in 24h mode |
| `cw_day()`, `cw_month()`, `cw_weekday()` | Current date |
| `cw_random(max)` | Random integer in `[0, max)` |
| `cw_log(text)` | Log line (visible in `esphome logs`) |
| `cw_rgb(r, g, b)` | 8-bit RGB channels to RGB565 |
| `cw_lerp_color(c1, c2, t)` | Blend two RGB565 colours (`t` clamped to `[0, 1]`) |
| `cw_scale_color(c, f)` | Scale RGB565 brightness by `f` (channels saturate; `f > 1` brightens) |
| `cw_hsv(h, s, v)` | HSV (hue 0..360 degrees, s/v 0..1) to RGB565 |

Colors are RGB565. Prefer the native helpers (`cw_rgb`, `cw_lerp_color`,
`cw_scale_color`, `cw_hsv`, `cw_draw_rle`, `cw_text_centered`,
`cw_clock_text`) over re-implementing the same helpers in each script.

Performance note: the script runs in an interpreter on the ESP32, so draw
with block primitives (`cw_fill_rect`, `cw_line`, `cw_text`) instead of
per-pixel loops in Berry.

### Local preview (host mock + GIF)

`tools/preview_berry.py` renders a Berry script on the host without flashing
the board. It builds the pinned Berry interpreter as a native CLI, runs the
unmodified script against a mock of the `cw_*` API backed by a 64x64 RGB565
framebuffer, advances a simulated `cw_millis()` clock at the firmware's 32 ms
frame interval, and converts sampled frames into an animated GIF with Pillow.
Text uses the real 5x7 bitmaps parsed from
`components/clockwise/gfx/glcdfont.c`.

The first run needs the Berry sources fetched by a normal firmware compile (the
compiled host CLI is cached in `.esphome/berry-cli/`) and `Pillow`:

```bash
uv run esphome compile clockwise.yaml   # fetches Berry sources into .esphome/
python3 tools/preview_berry.py scripts/glyphrain.be   # -> docs/glyphrain-preview.gif
# or if Pillow is not installed in the global Python:
uv run --with pillow python tools/preview_berry.py scripts/glyphrain.be --out docs/glyphrain-preview.gif
```

Useful options: `--seconds 6`, `--warmup-ms 1000`, `--step-ms 32`,
`--sample-every 2`, `--scale 4`, `--time 12:34`, `--12h` (preview 12-hour
display mode), and `--berry PATH` to use an existing host Berry CLI instead of
building/caching one.

Preview of `scripts/glyphrain.be` (generated with this tool):
[`docs/glyphrain-preview.gif`](docs/glyphrain-preview.gif).

Preview of `scripts/beagle.be`:
[`docs/beagle-preview.gif`](docs/beagle-preview.gif).

Preview of `scripts/house.be` (procedural landscape, daytime):
[`docs/house-preview.gif`](docs/house-preview.gif). Regenerate with:

```bash
uv run --with pillow python tools/preview_berry.py scripts/house.be --out docs/house-preview.gif
```

### Live preview on the docs site

The GitHub Pages gallery (`docs/`) runs the unmodified Berry scripts in the
browser: clicking a clockface fetches `scripts/<name>.be` from this repo's
`main` branch on raw GitHub and executes it in a WebAssembly build of the same
Berry VM, rendering the 64x64 RGB565 framebuffer to a canvas with the current
local time. If the VM or fetch fails, the gallery falls back to the animated
GIF. See [`docs/live-preview.md`](docs/live-preview.md) for the architecture
and the checklist of when to update each file.

Rebuild the browser runtime after changing `tools/berry_wasm/host.c` or a
`cw_*` API/primitive/font (uses local `emcc`, or re-runs in the
`emscripten/emsdk` Docker image):

```bash
bash tools/build_berry_wasm.sh   # -> docs/berry-runtime.js
```

### Uploading / switching scripts at runtime

Home Assistant actions (ESPHome API services):

- `upload_clockface_script(name, content)` — writes `<name>.be` to littlefs
  (returns status in the device log). Reboot to pick up new scripts.
- `list_clockface_scripts` — logs the scripts present in littlefs.
- `set_clockface(name)` — switches the active clockface by name at runtime.

The `select` entity "Active Clockface" also switches by name, and the local web
panel calls the same component methods. Script faces are included in the
clockface rotation automatically.

To upload a local script from the command line (writes it to littlefs and
reactivates the matching face so the change takes effect immediately):

```bash
uv run python tools/upload_berry.py scripts/glyphrain.be
# override the device or face name if needed:
uv run python tools/upload_berry.py scripts/glyphrain.be --host matrix-display.local --face Matrix
```

The device defaults to `matrix-display.local` (or `CLOCKWISE_HOST`). The script
name/face are derived from the filename (`my_face.be` → `My face`); a brand-new
script filename still needs a reboot to be registered at boot.
