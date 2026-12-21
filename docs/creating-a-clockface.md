# Creating a clockface

**New clockfaces for this firmware are Berry scripts** stored as `scripts/<name>.be`
and seeded into the `scripts` littlefs partition. They are editable and
uploadable without recompiling the firmware, previewable on the host, and
discovered automatically at boot.

All clockfaces in this repository are Berry scripts; no C++ faces are
registered in `clockwise.yaml`. The component retains legacy C++ clockface
support for compatibility only—do not start new faces in C++.

- **Path A — create a new clockface** as a Berry script (`scripts/<name>.be`).
- **Path B — migrate a legacy C++ clockface** to a Berry script (mapping guide
  for porting old C++ faces).
- **Appendix — historical legacy C++ reference**.

## Path A — create a new clockface as a Berry script

### 1. Understand the script contract

Create `scripts/<name>.be`. The filename determines the face name at boot:
`station.be` -> `Station`, `my_house.be` -> `My house`.

```berry
import string          # only if you use string.format()

var state = 0          # module-level state lives for the active VM

def setup()            # optional: called once when the face is activated
  state = 0
  cw_clear(0x0000)
end

def update()           # required: called every frame (~30 fps)
  cw_clear(0x0000)     # scripts redraw the full frame each update()
  cw_text(2, 20, string.format("%02d:%02d", cw_hour(), cw_minute()), 0xFFFF, 1)
end
```

Rules to know:

- `setup()` is optional; `update()` is required.
- `update()` must redraw the whole frame; script faces are not double-buffered
  and there is no `beginFrame()` hook.
- Declare function locals with `var` (for example `var x = 0`). Unqualified
  assignments to names declared at module scope update those variables.
- Each activation creates a fresh Berry VM, so script globals start clean and
  `setup()` runs again whenever the face is selected.
- Module imports available in the pinned build include `string`, `math`,
  `time`, `global`, `sys`, and `gc`.
- Keep critical content out of `y=54..63` if notifications may be shown; the
  overlay temporarily covers that bottom strip.

### 2. Native API (`cw_*` globals)

| Function | Description |
|---|---|
| `cw_clear(color)` | Fill whole screen (RGB565) |
| `cw_pixel(x, y, color)` | Draw a pixel |
| `cw_fill_rect(x, y, w, h, color)` | Filled rectangle (clips to screen) |
| `cw_frame_rect(x, y, w, h, color)` | Rectangle outline |
| `cw_line(x0, y0, x1, y1, color)` | Line |
| `cw_circle(x, y, r, color)` | Circle outline |
| `cw_fill_circle(x, y, r, color)` | Filled circle |
| `cw_text(x, y, text, color, size [, bg])` | Text on built-in 5x7 font |
| `cw_text_width(text, size)` | Pixel width of text |
| `cw_text_centered(y, text, color, size [, bg])` | Text horizontally centred on the panel |
| `cw_digits(style, x, y, value, count, color [, alt])` | Draw `count` zero-padded decimal digits of `value` in a shared clock-digit style (see below) |
| `cw_draw_rle(x, y, runs [, color])` | Draw rectangle-run sprites (4-int runs with `color`, 5-int runs with per-run colour) |
| `cw_width()`, `cw_height()` | Display size (64x64) |
| `cw_safe_height()` | Height above the bottom notification overlay (keep critical info at `y < cw_safe_height()`; 54 on 64x64) |
| `cw_millis()` | Milliseconds since boot |
| `cw_hour()`, `cw_hour24()`, `cw_minute()`, `cw_second()` | Current time (`cw_hour()` is the 12h/24h display hour; `cw_hour24()` for math) |
| `cw_is_24h()`, `cw_is_pm()` | Current format flag / whether the hour is PM |
| `cw_clock_text([sep] [, with_seconds])` | Current display time, honouring 24h/12h |
| `cw_ampm()` | `"AM"`/`"PM"` in 12h mode, empty in 24h mode |
| `cw_day()`, `cw_month()`, `cw_weekday()` | Current date (`cw_weekday()` 0 = Sunday) |
| `cw_random(max)` | Random integer in `[0, max)` (0 if `max <= 0`) |
| `cw_log(text)` | Log line (visible in `esphome logs`) |
| `cw_rgb(r, g, b)` | 8-bit RGB to RGB565 |
| `cw_lerp_color(c1, c2, t)` | Blend RGB565 colours, `t` clamped to `[0, 1]` |
| `cw_scale_color(c, f)` | Scale RGB565 brightness, channels saturate |
| `cw_hsv(h, s, v)` | HSV (degrees, 0..1, 0..1) to RGB565 |

`cw_digits` renders the shared digit styles from
`components/clockwise/clock_digits.h`; `value` is taken modulo `10^count` and
drawn most-significant digit first with the style's fixed pitch. For bitmap
styles `alt` is an optional drop-shadow colour drawn at `(+1, +1)`; for
seven-segment styles it is the unlit/ghost segment colour (omit it to skip
unlit segments). For example:

```berry
cw_digits("arcade", 5, 3, cw_hour(), 2, text_col)              # HH
cw_digits("seg", 20, 3, cw_minute(), 2, lit_col, ghost_col)    # MM
```

| Style | Glyphs / geometry | Pitch | `alt` |
|---|---|---|---|
| `arcade` | Bold 5x7 arcade | 6 | optional +1,+1 shadow |
| `arcade2` | Bold 5x7 at 2x (10x14) | 12 | optional +1,+1 shadow |
| `block` | Bold 6x8 block | 7 | optional +1,+1 shadow |
| `hud` | Bold 6x8 italic HUD | 7 | optional +1,+1 shadow |
| `seg` | Compact 5x7 seven-segment | 6 | unlit/ghost segment colour |
| `seg_large` | Large 6x9 seven-segment | 7 | unlit/ghost segment colour |
| `tiny` | Tiny 3x5 arcade | 4 | optional +1,+1 shadow |
| `tiny2` | Tiny 3x5 at 2x (6x10) | 8 | optional +1,+1 shadow |
| `tiny_wide` | Tiny 3x5 stretched 2x horizontally | 7 | optional +1,+1 shadow |
| `led` | Tiny 3x5 as 2x2 LED dots on 3px pitch | 12 | optional +1,+1 shadow |

Use `cw_digits` instead of copying digit tables or per-digit render loops; keep
only genuinely bespoke one-off glyph styles local.

Colors are RGB565; use `cw_rgb(...)` for readable literals and the other
native helpers instead of redefining `rgb`/`lerp_color`/`draw_rle` per script.

`cw_text(x, y, text, color, size)` draws transparently; pass a sixth `bg`
argument for an opaque background. The face's text state is not persisted
between calls, so specify color/size on each call.

### 3. Drawing and timing patterns

- Use `cw_millis()` for animation deltas. Clamp/sanitize deltas (for example
  fall back to 32 ms if `dt > 500` or `dt < 0`).
- Module-level lists/maps hold state; use `.push(value)` and `list[i]`.
- Use integer math where possible (`int(x)` truncates; `/` produces a real).
  `math` provides `sin`, `cos`, `floor`, `ceil`, etc.
- Prefer block primitives (`cw_fill_rect`, `cw_text`) over per-pixel loops in
  Berry, and precompute static tables/shapes in `setup()`.
- Sprites have no native blitter: encode them as rectangle runs (see
  `scripts/plumber.be`) or procedural drawing.
- Complete references: `scripts/station.be` (sky gradient, time-of-day
  logic, animated train), `scripts/glyphrain.be` (glyph columns), `scripts/beagle.be`
  and `scripts/christmas.be`.

### 4. Preview locally (no flashing)

`tools/preview_berry.py` renders the script on the host with a mock of the
`cw_*` API and writes an animated GIF:

```bash
# run from the repository root
uv run --with pillow python tools/preview_berry.py scripts/my_face.be --out /tmp/my_face.gif
# useful options: --time 23:30 --seconds 6 --warmup-ms 1000 --scale 4
```

The first run needs the Berry sources fetched by a normal firmware compile
(`uv run esphome compile clockwise.yaml`); the host CLI is cached in
`.esphome/berry-cli/`. Check both day and night times if the face reacts to the
clock.

### 5. Register and deploy the script

Scripts do **not** need a `clockwise.yaml` entry and there is no `symlink://`
source: put the file in `scripts/`. On boot the component
builds a table of `scripts/*.be`, seeds any missing file into littlefs
(write-if-missing), discovers every `*.be` in littlefs, and registers it under
the derived display name. The "Active Clockface" select entity and rotation
include script faces automatically.

Option 1 — built-in script:

1. Save it as `scripts/my_face.be` in the firmware repo.
2. Compile and flash/OTA the firmware (`uv run esphome compile clockwise.yaml`,
   then `uv run esphome upload clockwise.yaml`) and reboot.
3. Existing littlefs files are **not** overwritten by seeding. To update an
   already-seeded script, overwrite it via `upload_clockface_script` /
   `tools/upload_berry.py`, or use a new filename.

Option 2 — runtime upload:

1. Upload and reactivate an existing script without reflashing:

   ```bash
   uv run python tools/upload_berry.py scripts/my_face.be
   # override the device or face name if needed:
   uv run python tools/upload_berry.py scripts/my_face.be --host clockwise.local --face "My face"
   ```

   The tool writes the script to littlefs and reactivates the matching face.
   A brand-new filename still needs a reboot to be discovered at boot.

2. Or call the ESPHome API services directly:
   - `upload_clockface_script` with `name` (for example `my_face`) and
     `content` (the script source), then reboot.
   - `list_clockface_scripts` to confirm the file exists.
   - `set_clockface(name)` with the derived display name (e.g. `My face`).
3. Watch `uv run esphome logs clockwise.yaml` for runtime output:
   - `[My face] loaded script 'my_face.be' (...)` on success
   - `[My face] compile error: ...` for Berry syntax/compile errors
   - `[My face] update() error: ...` if the script throws at runtime

Note: a syntax error in `*.be` is not caught by `esphome compile` because
scripts are compiled by Berry on the device when the face is activated; use
`tools/preview_berry.py` to catch it on the host first.

### New clockface checklist

- [ ] File saved as `scripts/<name>.be` with a valid name (`[A-Za-z0-9_-]+`) and
      the intended display name derived from the filename.
- [ ] `update()` redraws the entire 64x64 frame (including background).
- [ ] All function-local variables are declared with `var`.
- [ ] Time deltas are guarded against large jumps.
- [ ] Colors are valid RGB565 values.
- [ ] Important content avoids the bottom 10 px (y=54..63) if notifications
      may be shown.
- [ ] Previewed at day/night (or relevant simulation options) with
      `tools/preview_berry.py`.
- [ ] Verified in `esphome logs` after selecting the face.

## Path B — migrate a legacy C++ clockface to Berry

Legacy C++ faces are no longer kept as separate repositories. This mapping is
kept for porting an old C++ face into `scripts/<name>.be` using Path A.

| C++ / Adafruit_GFX | Berry script |
|---|---|
| `_display->fillScreen(c)` | `cw_clear(c)` |
| `_display->drawPixel(x, y, c)` | `cw_pixel(x, y, c)` |
| `_display->fillRect(x, y, w, h, c)` | `cw_fill_rect(x, y, w, h, c)` |
| `_display->drawRect(x, y, w, h, c)` | `cw_frame_rect(x, y, w, h, c)` |
| `_display->drawLine(x0, y0, x1, y1, c)` | `cw_line(x0, y0, x1, y1, c)` |
| `_display->drawCircle(x, y, r, c)` | `cw_circle(x, y, r, c)` |
| `_display->fillCircle(x, y, r, c)` | `cw_fill_circle(x, y, r, c)` |
| `setFont` + `setCursor` + `print` | `cw_text(x, y, text, color, size [, bg])` (built-in 5x7 font only) |
| text pixel width | `cw_text_width(text, size)` |
| `_display->width()` / `height()` | `cw_width()` / `cw_height()` |
| `millis()` | `cw_millis()` |
| `random(max)` | `cw_random(max)` (0..max-1; returns 0 if `max <= 0`) |
| `dateTime->getHour()` | `cw_hour()` |
| `dateTime->getMinute()` | `cw_minute()` |
| `dateTime->getSecond()` | `cw_second()` |
| `dateTime->getDay()` | `cw_day()` |
| `dateTime->getMonth()` | `cw_month()` |
| `dateTime->getWeekday()` | `cw_weekday()` (0 = Sunday) |
| `ESP_LOGI(...)` | `cw_log(text)` (shows in `esphome logs`) |

Migration notes:

- Replace the C++ `setup()` with a Berry `setup()` that initializes arrays and
  constants and clears the screen.
- Replace `update()` with a full-frame redraw using `cw_millis()` for time
  deltas.
- Replace member arrays/structs with Berry lists or maps; keep state at module
  scope.
- Convert `PROGMEM` bitmaps/sprites into rectangle runs (as in
  `scripts/plumber.be`) or procedural drawing. Custom `GFXfont` fonts become
  `cw_text` or hand-drawn bitmaps; event handling has no script equivalent.
- Once the script face is live and verified, no `clockwise.yaml` entry is
  needed; the repository does not ship legacy C++ face sources.

## Appendix — legacy C++ reference (historical)

The component retains legacy C++ wrapper support for compatibility, but this
repository ships no C++ clockfaces and new faces must be Berry scripts.

A legacy C++ clockface implements `class Clockface : public IClockface`:

```cpp
// Clockface.h
#pragma once
#include <Arduino.h>
#include <Adafruit_GFX.h>
#include <IClockface.h>
#include <CWDateTime.h>

class Clockface : public IClockface {
 public:
  Clockface(Adafruit_GFX* display);
  void setup(CWDateTime* dateTime) override;
  void update() override;
  // Optional, for incremental faces on double-buffered targets:
  void beginFrame() override {}
  bool needsDoubleBuffer() const override { return false; }
};
```

If a legacy C++ face were configured, it would be registered in `clockwise.yaml`
under `clockwise.clockfaces` with a relative `source` (never an absolute local
path). This repository currently has no such entries:

```yaml
clockwise:
  clockfaces: []
```

If the face only draws deltas over a persistent background and relies on the
double buffer, `needs_double_buffer: true` requires implementing `beginFrame()`
to repaint the static background before `update()`.

C++ faces can use `Locator::getDisplay()`, sprites, `cw-gfx-engine`,
`cw-commons`, the event bus, custom fonts, and `beginFrame()`/double-buffer
control.
