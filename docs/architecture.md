# Architecture

Clockwise runs on an ESP32 driving a 64x64 HUB75 LED matrix through ESPHome.
Clockfaces are **Berry scripts** stored as `*.be` files on a dedicated littlefs
partition and loaded at boot. The component still contains legacy C++ clockface
wrapper support for backwards compatibility, but no C++ faces are registered in
`clockwise.yaml` and this repository ships only Berry faces.

This document records the main architectural choices and their consequences.

## System overview

```
clockwise.yaml
  ├── HUB75 display (64x64, double buffer, 32 ms update)
  ├── SNTP time source
  ├── ESPHome API services (set_clockface, upload/list scripts, notifications)
  ├── standalone HTTP panel (esp_http_server, port 80, /web/index.html)
  └── clockwise component
        ├── ClockwiseComponent (main-loop command queue, NVS settings)
        │     ├── ESPHomeGFXWrapper (Adafruit_GFX -> ESPHome Display)
        │     ├── SDL-free notification overlay (bottom 10 px)
        │     └── ClockfaceManager
        │           └── ScriptClockface per littlefs "*.be" file
        │               (legacy C++ wrapper support remains in the component)
        ├── ClockwiseWebServer (thin JSON/query handlers -> component queue)
        └── ScriptStorage (littlefs over the "scripts" partition)
```

At each display tick (`update_interval: 32ms`) ESPHome calls
`ClockwiseComponent::draw()`:

1. `ClockfaceManager::update()` applies rotation if enabled and switches the
   active face when required.
2. If the active face changed, its `setup()` runs once.
3. `beginFrame()` runs (double-buffer reseed hook for legacy C++ faces; no-op
   for script faces), then `update()` draws the frame.
4. Notification overlay is rendered on top of the frame when active.

## Structural decisions

### 1. Clockfaces are Berry scripts

**All clockfaces are Berry scripts** under `scripts/<name>.be`: they are
editable without recompiling the firmware, uploadable at runtime, stored as
plain text on littlefs, and seeded automatically into the build. The legacy
C++ clockface interface remains in the component for compatibility, but no C++
faces are configured in this repository and new faces must be Berry scripts.
Faces that would need heavy native work should first be evaluated as scripts
using block primitives, precomputed tables, and rectangle-run sprites (as in
`scripts/plumber.be`).

All faces are `IClockface` implementations registered in the same
`ClockfaceManager`, so selection by name, rotation, and the display loop are
unified.

### 2. Dedicated `scripts` partition for littlefs

`partitions.csv` keeps two 1.5 MB OTA app slots and shrinks NVS to 64 KB,
leaving an 896 KB `scripts` data partition for littlefs. Using the
`ESP_PARTITION_SUBTYPE_DATA_SPIFFS` subtype is intentional: it is the generic
ESP-IDF data-partition subtype used to locate the partition; the filesystem
itself is littlefs, mounted by `ScriptStorage`.

The partition is formatted on first mount failure. Files live in the
filesystem root and only `*.be` files are registered as clockfaces.

Changing the partition layout requires a one-time USB flash; OTA only updates
the app slots.

### 3. Script discovery and boot-time registration

At `ClockwiseComponent::setup()`:

1. Legacy C++ faces (if any are configured in `clockwise.yaml`) are registered
   from the generated `clockface_registry`; none are configured here.
2. `ScriptStorage::init()` mounts littlefs (formatting if needed).
3. Embedded built-in scripts from the repo's `scripts/*.be` and the web UI
   from `web/index.html` are seeded with write-if-missing semantics (existing
   files are never overwritten; the UI lives at `/web/index.html`).
4. Every `*.be` file in littlefs root is listed, sorted, and registered as a
   `ScriptClockface`.
5. The display name is derived from the filename: `station.be` -> `Station`,
   `my_house.be` -> `My house`.
6. `ClockfaceManager` is initialized with the time provider.

Because the face list is built at boot, uploading a script through the API
writes the file immediately but requires a reboot to register the new face.
Rotation automatically includes all registered script faces.

### 4. One Berry VM per active script face, created on demand

Only one script face runs at a time. `ScriptClockface::setup()` destroys any
previous VM and creates a fresh `bvm` for the selected face, registers the
`cw_*` bindings, reads the script from littlefs into memory, compiles it with
`be_loadbuffer`, calls top-level code, and then calls optional `setup()`.

Runtime failures (compile error, missing `update`, Python/Berry exception) are
logged and mark that runtime as broken; the rest of the firmware keeps running.
Switching away and back starts from a clean VM and re-runs `setup()`.

This trades a small setup cost on face switch for:

- strict isolation between scripts,
- bounded memory use (no idle VMs for inactive faces),
- simple error handling and state reset.

### 5. Scripts are loaded from memory; Berry filesystem I/O is disabled

The firmware owns littlefs and passes script source to Berry as an in-memory
buffer. Berry's own file-system module and bytecode loader/saver are disabled
(`BE_USE_FILE_SYSTEM=0`, `BE_USE_BYTECODE_LOADER=0`,
`BE_USE_BYTECODE_SAVER=0`), which saves flash and avoids duplicating storage
access. The port hooks (`be_fopen`, `be_fread`, etc.) are stubbed in
`components/clockwise/berry_glue.c`.

### 6. Small flat `cw_*` native API

Scripts draw through global C functions (`cw_clear`, `cw_fill_rect`,
`cw_line`, `cw_text`, ...) backed by the same `Adafruit_GFX` wrapper used by
C++ faces, and read time through `cw_hour()` / `cw_minute()` /
`cw_second()` / date getters. The API surface is deliberately flat and small:
it is stable for scripts, cheap in flash/RAM, and keeps the Berry bindings
independent of C++ class layout. Shared drawing/utility helpers (`cw_rgb`,
`cw_lerp_color`, `cw_scale_color`, `cw_hsv`, `cw_draw_rle`,
`cw_text_centered`, `cw_clock_text`, `cw_ampm`, `cw_safe_height`, `cw_digits`)
live in the native layer too, so scripts do not need to duplicate them and stay
consistent across faces. `cw_digits(style, x, y, value, count, color [, alt])`
centralises the shared clock-digit fonts and render loops (arcade, block, HUD
italic, seven-segment, tiny/LED); `components/clockwise/clock_digits.h` holds
the glyph tables/geometry and is included by both the firmware and the WASM
host, while `tools/preview_berry.py` mirrors the same styles in its host mock.

Script faces redraw the whole frame during `update()`. They do not use the
double-buffer reseed hook (`needsDoubleBuffer()` stays false, `beginFrame()` is
a no-op), which keeps the script contract simple and avoids partial-frame
artifacts.

### 7. Notifications are an overlay, not a clockface

Home Assistant notifications are stored in `ClockwiseComponent` and rendered
after the active face's `update()` as a bottom 10 px bar (y=54..63). Face text
state is saved/restored around the overlay, and the face keeps running
underneath; expiry simply stops drawing the overlay. Non-scrolling messages are
limited to about 10 characters on the 64 px width.

### 8. Third-party libraries come from PlatformIO, not vendored source

`components/clockwise/__init__.py` registers dependencies with
`cg.add_library()` (emitting `lib_deps`):

| Dependency | Reference | Why |
|---|---|---|
| Berry | `https://github.com/berry-lang/berry.git#10dea6a6d1551b141c4de7e18c5593034c7b1e2b` | No suitable PlatformIO registry package exists. Upstream newer than this commit expects generated precompiled object tables; this commit builds in pure C with `BE_USE_PRECOMPILED_OBJECT=0`. |
| littlefs | `anurag3301/littlefs@2.11.6` | PlatformIO registry package wrapping littlefs 2.11.3; pinned version. |

Local files under `components/clockwise/` are limited to configuration and
port glue:

- `berry_conf.h` — minimal Berry configuration: 32-bit ints, single-precision
  floats, no precompiled tables, no bytecode/file modules, no debug/perf
  overhead, `BE_STACK_TOTAL_MAX=4000`, only `string`, `math`, `time`,
  `global`, `sys`, and `gc` modules enabled.
- `berry_glue.c` — native module table and minimal port functions.

PlatformIO compiles upstream Berry sources from `src/`; upstream's
`default/be_modtab.c` and `default/be_port.c` are outside `src/`, so their
small equivalents live in `berry_glue.c`. The component directory is added to
the include path so Berry's `#include "berry_conf.h"` resolves to our config.

littlefs is compiled with `-DLFS_NO_DEBUG`, `-DLFS_NO_WARN`,
`-DLFS_NO_ERROR`, and `-DLFS_NO_ASSERT` to keep logs and flash small.

`lib/` remains only for project-local shared libraries (`cw-gfx-engine`,
`cw-commons`), not third-party code. The Adafruit GFX core is the deliberate
exception under `components/clockwise/gfx/`: the registry GFX library is
Arduino-only and is excluded under ESP-IDF with `lib_compat_mode=strict`.

The `clockwise.yaml` config keeps `toolchain: platformio` because the
component relies on global `-I` flags added with `cg.add_build_flag()`;
ESPHome's native-IDF backend drops those flags (noted in the YAML comment).

### 9. Runtime control via ESPHome services and local HTTP panel

The ESPHome API stays enabled by default; its services and entities share the
same `ClockwiseComponent` state as the standalone web panel, so either front
end sees the other's changes and both persist settings in NVS.

`ClockwiseWebServer` is a deliberately small `esp_http_server` integration
(port 80, 2 client sockets, 4 KB task stack, fixed stack buffers, no ESPHome
`web_server` component). Handlers queue mutations for the main loop instead of
touching display/Berry state from the HTTP task; script uploads stream to a
temporary littlefs file and rename atomically. littlefs is compiled with
`-DLFS_THREADSAFE` and a recursive mutex so HTTP file access is safe alongside
main-loop script loading. The UI itself is `web/index.html`: a self-contained
mobile page seeded into littlefs and streamed in 256-byte chunks, so it can be
updated independently of the firmware. See [`web-panel.md`](web-panel.md) for
the endpoint contract and v1 scope.

`clockwise.yaml` exposes API services:

- `upload_clockface_script(name, content)` — validates `[A-Za-z0-9_-]+` name
  (with optional `.be`), writes/overwrites `<name>.be` in littlefs.
- `list_clockface_scripts` — logs `*.be` files currently in littlefs.
- `set_clockface(name)` — switches the active face by name (works for Berry
  script faces and any legacy C++ faces).
- `show_notification` / `clear_notification` — bottom-bar overlay.

The `select` entity "Active Clockface" (`select: platform: clockwise`) also
switches by name. Its option list is built at boot from the registered faces
(every `*.be` script in littlefs, plus any legacy C++ faces if configured), so
a script uploaded at runtime appears in Home Assistant after a device restart —
no firmware reflash needed. Rotation also discovers and includes script faces
automatically at boot.

The local HTTP panel exposes the same operations on `http://<device>/` (see
[`web-panel.md`](web-panel.md)); no Home Assistant connection is required for
face switching, brightness, rotation, date/time settings (24h/12h format and
timezone), notifications, script/UI upload, or restart. Time settings persist
in NVS; timezone overrides are parsed from POSIX TZ on-device into ESPHome's
`ParsedTimezone` and applied with `time::set_global_tz()`.

## Limitations / future work

- Script faces have no general-purpose sprite blitter, arbitrary custom fonts,
  or event bus; use the shared `cw_digits` styles for clock numerals, encode
  sprites as rectangle runs (see `scripts/plumber.be`) and draw with the
  provided `cw_*` primitives instead of adding a new C++ face.
- Berry execution is interpreted and slower than C++; performance-sensitive
  scripts should use block primitives rather than per-pixel loops.
- Updating a built-in script in `scripts/*.be` does not overwrite an existing
  littlefs file (write-if-missing). Update it with
  `upload_clockface_script` or use a new filename/clear the partition.
- Script list changes require a reboot to register new faces.
- The Berry version is intentionally pinned to a known-good pure-C build
  commit; moving to newer upstream requires solving precompiled table
  generation or maintaining patches.
