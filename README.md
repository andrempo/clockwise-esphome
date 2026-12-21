# clockwise-esphome

ESPHome firmware for **Clockwise**, a Wi-Fi 64×64 HUB75 LED matrix wall clock.
The firmware ships with 33 animated clockfaces written in
[Berry](https://github.com/berry-lang/berry), a standalone local web control
panel, and ESPHome/Home Assistant APIs.

**Live gallery and browser preview:**
[andrempo.github.io/clockwise-esphome](https://andrempo.github.io/clockwise-esphome/)
— open any clockface to run its unmodified Berry script in a WebAssembly build
of the same Berry VM used on the device.

## Features

- **64×64 HUB75 display** driven by ESPHome on an ESP32.
- **Berry clockfaces** stored as `*.be` scripts on a dedicated littlefs
  partition; editable and uploadable without rebuilding the firmware.
- **Standalone web panel** at `http://clockwise.local/` for switching faces,
  brightness, rotation, time format, timezone, notifications, script upload and
  restart — no Home Assistant required.
- **Home Assistant integration** via the ESPHome API, with matching entities and
  services.
- **Host preview tools**: render scripts to GIFs with `tools/preview_berry.py`
  or run them live in the browser gallery.
- **OTA updates** after the initial USB flash.

## Hardware

The default configuration targets:

- an ESP32 board matching ESPHome's `esp32-trinity` HUB75 preset;
- a 64×64 HUB75 RGB LED matrix panel (E pin on `GPIO18`);
- 4 MB flash;
- an optional LDR light sensor on `GPIO35` (exposed as the `Luminosity`
  sensor; automatic dimming is not enabled by default).

If your board or panel uses different pins, adjust the `display:` section of
`clockwise.yaml`.

## Documentation

- [`docs/architecture.md`](docs/architecture.md) — runtime architecture and
  design decisions (script VM, littlefs partition, PlatformIO deps, API).
- [`docs/creating-a-clockface.md`](docs/creating-a-clockface.md) — how to
  create a clockface as a Berry script, the complete `cw_*` API reference, and
  legacy C++→Berry migration notes.
- [`docs/web-panel.md`](docs/web-panel.md) — standalone local HTTP control
  panel (endpoints, littlefs-backed UI, persistence, memory footprint).
- [`docs/live-preview.md`](docs/live-preview.md) — live Berry-in-the-browser
  preview on the GitHub Pages gallery (WASM runtime, files, when to rebuild).

## Quick start

Requirements: Git, Python 3.12+, and
[`uv`](https://docs.astral.sh/uv/). `uv` installs ESPHome from
`pyproject.toml`; the first firmware compile also fetches the pinned Berry and
littlefs dependencies via PlatformIO.

```bash
git clone https://github.com/andrempo/clockwise-esphome.git
cd clockwise-esphome
cp secrets.example.yaml secrets.yaml
# edit secrets.yaml with your WiFi credentials (never commit it)
uv sync
uv run esphome compile clockwise.yaml
```

The partition table in `partitions.csv` differs from the stock ESPHome layout,
so the **first install must go over USB**:

```bash
uv run esphome run clockwise.yaml
# or select a specific serial port:
uv run esphome run clockwise.yaml --device /dev/ttyUSB0
```

After the first USB flash, updates can go over the air:

```bash
uv run esphome upload clockwise.yaml
uv run esphome logs clockwise.yaml
```

The device advertises itself as `clockwise.local` (or use its IP address). If
mDNS is not available on your network, set `CLOCKWISE_HOST` or pass `--host`
to the upload tool described below.

> **Security note:** out of the box the local web panel and ESPHome API have
> no authentication/encryption, and OTA has no password. Use the device on a
> trusted LAN or add ESPHome `api.encryption`, `ota.password` and Wi-Fi AP
> credentials to `clockwise.yaml` and `secrets.yaml`.

## Local web control panel

By default the firmware serves a mobile-first English control panel at
`http://clockwise.local/` (or the device IP) from its own minimal HTTP server —
no Home Assistant required. The page source is [`web/index.html`](web/index.html);
it is seeded into littlefs at `/web/index.html` on boot when missing and served
in chunks, so UI edits do not need a firmware rebuild once uploaded to littlefs.

The panel is centered on switching clockfaces by tapping a large name list,
with brightness, rotation, date/time settings (24h/12h format and timezone
presets or custom POSIX TZ), notifications, `.be` script upload (streaming with
progress), live status (active face, time sync, heap, IP), and restart in
secondary cards. See [`docs/web-panel.md`](docs/web-panel.md) for endpoints and
design notes. The ESPHome API remains enabled by default and mirrors the same
state; NVS persists active face, brightness, rotation, interval, time format,
and timezone override.

## Clockfaces (Berry)

Clockfaces are written in [Berry](https://github.com/berry-lang/berry) and
stored on the `scripts` littlefs partition as `<name>.be` files (see
[`docs/creating-a-clockface.md`](docs/creating-a-clockface.md)). All faces in
this repository are Berry scripts; no C++ faces are registered in
`clockwise.yaml`, although the component retains legacy C++ wrapper support for
backwards compatibility.

On boot every `*.be` file found in the filesystem root is registered as a
clockface. The face name is derived from the filename: `station.be` → `Station`,
`my_house.be` → `My house`. Built-in scripts from `scripts/` in this repo are
seeded into littlefs on first boot if missing (existing files are never
overwritten).

### Script contract

```berry
# optional, called once when the face is activated
def setup()
end

# required, called every frame (~30 fps); must redraw the frame
def update()
end
```

Scripts draw through flat `cw_*` globals: drawing primitives
(`cw_clear`, `cw_fill_rect`, `cw_text`, `cw_digits`, `cw_draw_rle`, ...),
RGB565/HSV colour helpers (`cw_rgb`, `cw_lerp_color`, `cw_scale_color`,
`cw_hsv`), and time/date getters (`cw_hour`, `cw_hour24`, `cw_minute`,
`cw_clock_text`, ...). See the complete
[`cw_*` API reference](docs/creating-a-clockface.md#2-native-api-cw_-globals).

Complete examples include `scripts/station.be` (sky gradient, time-of-day
logic, animated train), `scripts/glyphrain.be` (glyph columns),
`scripts/house.be` (procedural landscape), `scripts/plumber.be` (rectangle-run
sprites), `scripts/beagle.be` and `scripts/christmas.be`.

Performance note: the script runs in an interpreter on the ESP32, so draw with
block primitives (`cw_fill_rect`, `cw_line`, `cw_text`, `cw_digits`) instead of
per-pixel loops in Berry.

## Local preview and browser gallery

`tools/preview_berry.py` renders a Berry script on the host without flashing
the board. It builds the pinned Berry interpreter as a native CLI, runs the
unmodified script against a mock of the `cw_*` API backed by a 64×64 RGB565
framebuffer, advances a simulated `cw_millis()` clock at the firmware's 32 ms
frame interval, and converts sampled frames into an animated GIF with Pillow.
Text uses the real 5×7 bitmaps parsed from
`components/clockwise/gfx/glcdfont.c`.

The first run needs the Berry sources fetched by a normal firmware compile (the
compiled host CLI is cached in `.esphome/berry-cli/`) and `Pillow`:

```bash
uv run esphome compile clockwise.yaml   # fetches Berry sources into .esphome/
uv run --with pillow python tools/preview_berry.py scripts/glyphrain.be --out /tmp/glyphrain.gif
# default output is docs/<script>-preview.gif
uv run --with pillow python tools/preview_berry.py scripts/house.be --out docs/house-preview.gif
```

Useful options: `--seconds 6`, `--warmup-ms 1000`, `--step-ms 32`,
`--sample-every 2`, `--scale 4`, `--time 12:34`, `--12h` (preview 12-hour
display mode), and `--berry PATH` to use an existing host Berry CLI instead of
building/caching one.

The GitHub Pages gallery (`docs/`) runs the unmodified Berry scripts in the
browser: clicking a clockface fetches `scripts/<name>.be` from this repo's
`main` branch on raw GitHub and executes it in a WebAssembly build of the same
Berry VM, rendering the 64×64 RGB565 framebuffer to a canvas with the current
local time. If the VM or fetch fails, the gallery falls back to the animated
GIF. See [`docs/live-preview.md`](docs/live-preview.md) for the architecture
and the checklist of when to update each file.

Rebuild the browser runtime after changing `tools/berry_wasm/host.c` or a
`cw_*` API/primitive/font (uses local `emcc`, or re-runs in the
`emscripten/emsdk` Docker image):

```bash
bash tools/build_berry_wasm.sh   # -> docs/berry-runtime.js
```

## Uploading / switching scripts at runtime

Home Assistant actions (ESPHome API services):

- `upload_clockface_script(name, content)` — writes `<name>.be` to littlefs
  (returns status in the device log). Reboot to pick up new scripts.
- `list_clockface_scripts` — logs the scripts present in littlefs.
- `set_clockface(name)` — switches the active clockface by name at runtime.
- `show_notification(message, duration_s)` / `clear_notification` — bottom-bar
  overlay.

The `select` entity "Active Clockface" also switches by name, and the local web
panel calls the same component methods. Script faces are included in the
clockface rotation automatically.

To upload a local script from the command line (writes it to littlefs and
reactivates the matching face so the change takes effect immediately):

```bash
uv run python tools/upload_berry.py scripts/glyphrain.be
# override the device or face name if needed:
uv run python tools/upload_berry.py scripts/glyphrain.be --host clockwise.local --face Glyphrain
```

The device defaults to `clockwise.local` (or `CLOCKWISE_HOST`). The script
name/face are derived from the filename (`my_face.be` → `My face`); a brand-new
script filename still needs a reboot before it is registered at boot.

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

## Project layout

| Path | What |
|---|---|
| `clockwise.yaml` | ESPHome configuration (compile target) |
| `secrets.yaml` | WiFi credentials (gitignored; copy from `secrets.example.yaml`) |
| `components/clockwise/` | `clockwise` component (manager, GFX wrapper, Berry glue, web server) |
| `scripts/*.be` | Berry clockface scripts, seeded into the `scripts` littlefs partition on boot |
| `web/index.html` | Standalone HTTP control panel UI, seeded into littlefs |
| `docs/` | Architecture, authoring guides, web panel/live preview docs and GitHub Pages gallery |
| `tools/` | Host preview/upload tools and the Berry WASM runtime builder |
| `lib/` | Project-local shared libraries (`cw-gfx-engine`, `cw-commons`) |
| `partitions.csv` | Flash partition table (two OTA slots + `scripts` littlefs partition) |

All clockfaces in this repository are Berry scripts under `scripts/*.be`.
The component still contains legacy C++ clockface wrapper plumbing, but no C++
faces are registered in `clockwise.yaml`; new faces must be Berry scripts.

## Notes and troubleshooting

- A **new script filename** needs a reboot before it appears in the face list
  (the registry is built at boot). Uploading over an existing face takes effect
  when that face is selected again or after a reboot.
- Built-in scripts in `scripts/*.be` are seeded **write-if-missing**. Updating
  a built-in script in the repo does not overwrite an existing littlefs copy;
  update it with `tools/upload_berry.py`, the web panel, or use a new filename.
- Berry syntax errors are only reported when the script is compiled on the
  device (or by `tools/preview_berry.py`), not by `esphome compile`. Check
  `uv run esphome logs clockwise.yaml` after selecting a face.
- If the display stays black with ESP-IDF 6.x, keep the `esp-idf` version
  pinned in `clockwise.yaml` (5.5.6) until the upstream HUB75 fix is available.

## License

MIT — see [`LICENSE`](LICENSE).
