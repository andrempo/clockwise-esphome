#!/usr/bin/env python3
"""Render a Berry clockface script on the host and export an animated GIF.

The real script (e.g. scripts/station.be) runs unmodified inside the project's
pinned Berry interpreter, compiled as a host CLI.  A Berry-side mock implements
the `cw_*` drawing/time API against a 64x64 RGB565 framebuffer, the driver
advances a fake clock like the ESP32 display loop (~32 ms frames), and Pillow
converts sampled frames into an animated GIF.

Requirements:
  - Pillow (python3 -m pip install pillow, or `uv run --with pillow python ...`)
  - Berry sources under .esphome/build/ (present after one firmware compile:
    `uv run esphome compile clockwise.yaml`), or pass --berry / set BERRY_BIN
    to an existing host Berry CLI binary.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SCRIPT = ROOT / "scripts" / "station.be"
GLCDFONT = ROOT / "components" / "clockwise" / "gfx" / "glcdfont.c"
WIDTH = 64
HEIGHT = 64
DEFAULT_TIME = "12:34"


def parse_ascii_font() -> list[tuple[int, int, int, int, int]]:
    """Read the 5x7 glyph columns from the firmware's glcdfont.c."""
    text = GLCDFONT.read_text()
    body = text[text.index("{") + 1 : text.index("}")]
    vals = [int(x, 16) for x in re.findall(r"0x[0-9A-Fa-f]{2}", body)]
    if len(vals) < 127 * 5:
        raise RuntimeError(f"unexpected glcdfont data in {GLCDFONT}")
    return [tuple(vals[c * 5 : c * 5 + 5]) for c in range(32, 127)]


def build_berry_binary(repo: Path, explicit: str | None) -> Path:
    if explicit:
        path = Path(explicit)
        if not path.is_file():
            sys.exit(f"error: Berry CLI not found: {path}")
        return path
    env = os.environ.get("BERRY_BIN")
    if env:
        path = Path(env)
        if not path.is_file():
            sys.exit(f"error: BERRY_BIN is not a file: {path}")
        return path

    cached = repo / ".esphome" / "berry-cli" / "berry"
    if cached.is_file():
        return cached

    sources = sorted((repo / ".esphome" / "build").glob("*/.piolibdeps/*/berry"))
    if not sources:
        sys.exit(
            "error: Berry sources not found under .esphome/build/.\n"
            "Run a firmware compile once (`uv run esphome compile clockwise.yaml`), "
            "or pass --berry PATH / set BERRY_BIN."
        )

    source = sources[0]
    work = repo / ".esphome" / "berry-cli" / "build"
    if work.exists():
        shutil.rmtree(work)
    shutil.copytree(source, work)

    # Modern toolchains require <cstdint> for the code generator sources.
    for rel in ("tools/coc/coc_string.h", "tools/coc/str_build.h"):
        p = work / rel
        text = p.read_text()
        if "#include <cstdint>" not in text:
            p.write_text("#include <cstdint>\n" + text)

    # Host CLI does not need the optional readline dependency.
    makefile = work / "Makefile"
    text = makefile.read_text()
    text = text.replace("CFLAGS    += -DUSE_READLINE_LIB", "# no readline")
    text = text.replace("LIBS      += -lreadline -ldl", "LIBS += -ldl")
    makefile.write_text(text)

    print(f"building host Berry CLI from {source.relative_to(repo)} ...")
    proc = subprocess.run(
        ["make", f"-j{os.cpu_count() or 2}"],
        cwd=work,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.exit("error: failed to build host Berry CLI")
    built = work / "berry"
    cached.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(built, cached)
    cached.chmod(0o755)
    return cached


def mock_berry_source(font: list[tuple[int, int, int, int, int]]) -> str:
    font_rows = ",\n".join("  [" + ", ".join(str(v) for v in glyph) + "]" for glyph in font)
    return f"""# Host mock of Clockwise's cw_* API (64x64 RGB565 framebuffer, millisecond clock).
import string
import math

var mock_canvas = []
var mock_now = 0
var mock_rng = 12345
var mock_start_h = 0
var mock_start_m = 0
var mock_weekday = 3
var mock_day = 17
var mock_month = 12
var mock_use_24h = 1

var MOCK_W = {WIDTH}
var MOCK_H = {HEIGHT}

var MOCK_FONT = [
{font_rows}
]

def mock_reset()
  mock_canvas = []
  var i = 0
  while i < MOCK_W * MOCK_H
    mock_canvas.push(0)
    i = i + 1
  end
end

def mock_set(x, y, c)
  if x >= 0 && x < MOCK_W && y >= 0 && y < MOCK_H
    mock_canvas[y * MOCK_W + x] = c & 0xFFFF
  end
end

def cw_fill_rect(x, y, w, h, c)
  x = int(x)
  y = int(y)
  w = int(w)
  h = int(h)
  var yy = y
  while yy < y + h
    var xx = x
    while xx < x + w
      mock_set(xx, yy, c)
      xx = xx + 1
    end
    yy = yy + 1
  end
end

def cw_clear(c)
  mock_reset()
  cw_fill_rect(0, 0, MOCK_W, MOCK_H, c)
end

def cw_frame_rect(x, y, w, h, c)
  cw_fill_rect(x, y, w, 1, c)
  cw_fill_rect(x, y + h - 1, w, 1, c)
  cw_fill_rect(x, y, 1, h, c)
  cw_fill_rect(x + w - 1, y, 1, h, c)
end

def cw_pixel(x, y, c)
  mock_set(int(x), int(y), c)
end

def cw_line(x0, y0, x1, y1, c)
  x0 = int(x0)
  y0 = int(y0)
  x1 = int(x1)
  y1 = int(y1)
  var dx = x1 - x0
  if dx < 0
    dx = -dx
  end
  var dy = y1 - y0
  if dy < 0
    dy = -dy
  end
  var sx = 1
  if x0 > x1
    sx = -1
  end
  var sy = 1
  if y0 > y1
    sy = -1
  end
  var err = dx - dy
  while true
    mock_set(x0, y0, c)
    if x0 == x1 && y0 == y1
      break
    end
    var e2 = err * 2
    if e2 > -dy
      err = err - dy
      x0 = x0 + sx
    end
    if e2 < dx
      err = err + dx
      y0 = y0 + sy
    end
  end
end

def cw_circle(cx, cy, r, c)
  cx = int(cx)
  cy = int(cy)
  r = int(r)
  if r <= 0
    mock_set(cx, cy, c)
    return
  end
  var outer = r * r
  var inner = (r - 1) * (r - 1)
  var y = -r
  while y <= r
    var x = -r
    while x <= r
      var d = x * x + y * y
      if d <= outer && d >= inner
        mock_set(cx + x, cy + y, c)
      end
      x = x + 1
    end
    y = y + 1
  end
end

def cw_fill_circle(cx, cy, r, c)
  cx = int(cx)
  cy = int(cy)
  r = int(r)
  var outer = r * r
  var y = -r
  while y <= r
    var x = -r
    while x <= r
      if x * x + y * y <= outer
        mock_set(cx + x, cy + y, c)
      end
      x = x + 1
    end
    y = y + 1
  end
end

def cw_text_width(t, s)
  if s == nil || s <= 0
    s = 1
  end
  return size(t) * 6 * s
end

def cw_text(x, y, t, color, sc, bg)
  if sc == nil || sc <= 0
    sc = 1
  end
  x = int(x)
  y = int(y)
  sc = int(sc)
  var i = 0
  while i < size(t)
    var code = string.byte(t[i])
    if bg != nil
      cw_fill_rect(x + i * 6 * sc, y, 5 * sc, 7 * sc, bg)
    end
    if code >= 32 && code <= 126
      var glyph = MOCK_FONT[code - 32]
      var col = 0
      while col < 5
        var bits = glyph[col]
        var row = 0
        while row < 7
          if ((bits >> row) & 1) != 0
            cw_fill_rect(x + (i * 6 + col) * sc, y + row * sc, sc, sc, color)
          end
          row = row + 1
        end
        col = col + 1
      end
    end
    i = i + 1
  end
end

# Shared digit tables/styles, mirroring components/clockwise/clock_digits.h.
var MOCK_ARCADE_DIGITS = [
  [31, 27, 27, 27, 27, 27, 31],
  [ 6, 14,  6,  6,  6,  6, 15],
  [31,  3,  3, 31, 24, 24, 31],
  [31,  3,  3, 31,  3,  3, 31],
  [27, 27, 27, 31,  3,  3,  3],
  [31, 24, 24, 31,  3,  3, 31],
  [31, 24, 24, 31, 27, 27, 31],
  [31,  3,  3,  6,  6, 12, 12],
  [31, 27, 27, 31, 27, 27, 31],
  [31, 27, 27, 31,  3,  3, 31]
]

var MOCK_BLOCK_DIGITS = [
  [30, 51, 51, 51, 51, 51, 51, 30],
  [12, 28, 12, 12, 12, 12, 12, 30],
  [30, 51,  3,  6, 12, 24, 48, 63],
  [30, 51,  3, 14,  3,  3, 51, 30],
  [ 6, 14, 30, 54, 63,  6,  6,  6],
  [63, 48, 48, 62,  3,  3, 51, 30],
  [30, 51, 48, 62, 51, 51, 51, 30],
  [63,  3,  6,  6, 12, 12, 12, 12],
  [30, 51, 51, 30, 51, 51, 51, 30],
  [30, 51, 51, 51, 31,  3, 51, 30]
]

var MOCK_TINY_DIGITS = [
  [7, 5, 5, 5, 7],
  [2, 6, 2, 2, 7],
  [7, 1, 7, 4, 7],
  [7, 1, 7, 1, 7],
  [5, 5, 7, 1, 1],
  [7, 4, 7, 1, 7],
  [7, 4, 7, 5, 7],
  [7, 1, 1, 1, 1],
  [7, 5, 7, 5, 7],
  [7, 5, 7, 1, 7]
]

var MOCK_SEG_MASKS = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]

var MOCK_SEG_RECTS = [
  [1, 0, 3, 1], [4, 1, 1, 2], [4, 4, 1, 2], [1, 6, 3, 1],
  [0, 4, 1, 2], [0, 1, 1, 2], [1, 3, 3, 1]
]

var MOCK_SEG_LARGE_RECTS = [
  [1, 0, 4, 1], [5, 1, 1, 3], [5, 5, 1, 3], [1, 8, 4, 1],
  [0, 5, 1, 3], [0, 1, 1, 3], [1, 4, 4, 1]
]

def mock_bitmap_digit(glyphs, cols, rows, pitch_x, pitch_y, dot_w, dot_h, shear_rows, contiguous, x, y, d, color)
  var r = 0
  while r < rows
    var bits = glyphs[d][r]
    var shift = 0
    if r < shear_rows
      shift = 1
    end
    if contiguous != 0
      var c = 0
      while c < cols
        if ((bits >> (cols - 1 - c)) & 1) != 0
          var s0 = c
          while c < cols && ((bits >> (cols - 1 - c)) & 1) != 0
            c = c + 1
          end
          cw_fill_rect(x + shift + s0 * pitch_x, y + r * pitch_y, (c - s0) * pitch_x, dot_h, color)
        else
          c = c + 1
        end
      end
    else
      var c = 0
      while c < cols
        if ((bits >> (cols - 1 - c)) & 1) != 0
          cw_fill_rect(x + shift + c * pitch_x, y + r * pitch_y, dot_w, dot_h, color)
        end
        c = c + 1
      end
    end
    r = r + 1
  end
end

def cw_digits(style, x, y, value, count, color, alt)
  var glyphs = nil
  var cols = 0
  var rows = 0
  var pitch_x = 1
  var pitch_y = 1
  var dot_w = 1
  var dot_h = 1
  var shear = 0
  var pitch = 0
  var contiguous = 1
  var seg_rects = nil
  if style == "arcade"
    glyphs = MOCK_ARCADE_DIGITS
    cols = 5
    rows = 7
    pitch = 6
  elif style == "arcade2"
    glyphs = MOCK_ARCADE_DIGITS
    cols = 5
    rows = 7
    pitch_x = 2
    pitch_y = 2
    dot_w = 2
    dot_h = 2
    pitch = 12
  elif style == "block"
    glyphs = MOCK_BLOCK_DIGITS
    cols = 6
    rows = 8
    pitch = 7
  elif style == "hud"
    glyphs = MOCK_BLOCK_DIGITS
    cols = 6
    rows = 8
    shear = 3
    pitch = 7
  elif style == "seg"
    seg_rects = MOCK_SEG_RECTS
    pitch = 6
  elif style == "seg_large"
    seg_rects = MOCK_SEG_LARGE_RECTS
    pitch = 7
  elif style == "tiny"
    glyphs = MOCK_TINY_DIGITS
    cols = 3
    rows = 5
    pitch = 4
  elif style == "tiny2"
    glyphs = MOCK_TINY_DIGITS
    cols = 3
    rows = 5
    pitch_x = 2
    pitch_y = 2
    dot_w = 2
    dot_h = 2
    pitch = 8
  elif style == "tiny_wide"
    glyphs = MOCK_TINY_DIGITS
    cols = 3
    rows = 5
    pitch_x = 2
    pitch_y = 1
    dot_w = 2
    dot_h = 1
    pitch = 7
  elif style == "led"
    glyphs = MOCK_TINY_DIGITS
    cols = 3
    rows = 5
    pitch_x = 3
    pitch_y = 3
    dot_w = 2
    dot_h = 2
    pitch = 12
    contiguous = 0
  else
    raise "value_error", "unknown digit style"
  end
  if count == nil || count <= 0
    return
  end
  count = int(count)
  if count > 9
    count = 9
  end
  x = int(x)
  y = int(y)
  value = int(value)
  var limit = 1
  var k = 0
  while k < count
    limit = limit * 10
    k = k + 1
  end
  var v = value % limit
  if v < 0
    v = 0
  end
  var div = int(limit / 10)
  var i = 0
  while i < count
    var d = int(v / div) % 10
    var dx = x + i * pitch
    if seg_rects != nil
      var mask = MOCK_SEG_MASKS[d]
      var s = 0
      while s < 7
        var rect = seg_rects[s]
        var sc = alt
        if (mask & (1 << s)) != 0
          sc = color
        end
        if sc != nil
          cw_fill_rect(dx + rect[0], y + rect[1], rect[2], rect[3], sc)
        end
        s = s + 1
      end
    else
      if alt != nil
        mock_bitmap_digit(glyphs, cols, rows, pitch_x, pitch_y, dot_w, dot_h, shear, contiguous, dx + 1, y + 1, d, alt)
      end
      mock_bitmap_digit(glyphs, cols, rows, pitch_x, pitch_y, dot_w, dot_h, shear, contiguous, dx, y, d, color)
    end
    div = int(div / 10)
    i = i + 1
  end
end

def cw_width()
  return MOCK_W
end

def cw_height()
  return MOCK_H
end

def cw_millis()
  return mock_now
end

def cw_random(maxv)
  mock_rng = (mock_rng * 1103515245 + 12345) & 0x7fffffff
  if maxv == nil || maxv <= 0
    return 0
  end
  return (mock_rng >> 8) % maxv
end

def cw_log(t)
end

def mock_total_seconds()
  return mock_start_h * 3600 + mock_start_m * 60 + int(mock_now / 1000)
end

def cw_hour()
  var h = int(mock_total_seconds() / 3600) % 24
  if mock_use_24h == 0
    h = h % 12
    if h == 0
      h = 12
    end
  end
  return h
end

def cw_hour24()
  return int(mock_total_seconds() / 3600) % 24
end

def cw_is_24h()
  if mock_use_24h != 0
    return true
  end
  return false
end

def cw_is_pm()
  return int(mock_total_seconds() / 3600) % 24 >= 12
end

def cw_minute()
  return int(mock_total_seconds() / 60) % 60
end

def cw_second()
  return mock_total_seconds() % 60
end

def cw_day()
  return mock_day
end

def cw_month()
  return mock_month
end

def cw_weekday()
  return mock_weekday
end

def cw_rgb(r, g, b)
  if r < 0
    r = 0
  elif r > 255
    r = 255
  end
  if g < 0
    g = 0
  elif g > 255
    g = 255
  end
  if b < 0
    b = 0
  elif b > 255
    b = 255
  end
  return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
end

def cw_lerp_color(c1, c2, t)
  if t == nil
    t = 0.0
  end
  if t < 0.0
    t = 0.0
  elif t > 1.0
    t = 1.0
  end
  var r1 = (c1 >> 11) & 0x1F
  var g1 = (c1 >> 5) & 0x3F
  var b1 = c1 & 0x1F
  var r2 = (c2 >> 11) & 0x1F
  var g2 = (c2 >> 5) & 0x3F
  var b2 = c2 & 0x1F
  var r = r1 + int((r2 - r1) * t)
  var g = g1 + int((g2 - g1) * t)
  var b = b1 + int((b2 - b1) * t)
  return (r << 11) | (g << 5) | b
end

def cw_scale_color(c, f)
  if f == nil
    f = 1.0
  end
  if f < 0.0
    f = 0.0
  end
  var r = int(((c >> 11) & 0x1F) * f)
  var g = int(((c >> 5) & 0x3F) * f)
  var b = int((c & 0x1F) * f)
  if r < 0
    r = 0
  elif r > 31
    r = 31
  end
  if g < 0
    g = 0
  elif g > 63
    g = 63
  end
  if b < 0
    b = 0
  elif b > 31
    b = 31
  end
  return (r << 11) | (g << 5) | b
end

def cw_hsv(h, s, v)
  if h == nil
    h = 0.0
  end
  if s == nil
    s = 0.0
  end
  if v == nil
    v = 0.0
  end
  h = h - math.floor(h / 360.0) * 360.0
  if h < 0.0
    h = h + 360.0
  end
  if s < 0.0
    s = 0.0
  elif s > 1.0
    s = 1.0
  end
  if v < 0.0
    v = 0.0
  elif v > 1.0
    v = 1.0
  end
  var c = v * s
  var hp = h / 60.0
  var t = hp - 2.0 * int(hp / 2.0)
  var x = c * t
  if t > 1.0
    x = c * (2.0 - t)
  end
  var m = v - c
  var r = 0.0
  var g = 0.0
  var b = 0.0
  var sector = int(hp)
  if sector == 0
    r = c
    g = x
  elif sector == 1
    r = x
    g = c
  elif sector == 2
    g = c
    b = x
  elif sector == 3
    g = x
    b = c
  elif sector == 4
    r = x
    b = c
  else
    r = c
    b = x
  end
  return cw_rgb(int((r + m) * 255.0 + 0.5), int((g + m) * 255.0 + 0.5), int((b + m) * 255.0 + 0.5))
end

def cw_draw_rle(x, y, runs, color)
  var i = 0
  var n = size(runs)
  if color == nil
    while i + 4 < n
      cw_fill_rect(x + runs[i], y + runs[i + 1], runs[i + 2], runs[i + 3], runs[i + 4])
      i = i + 5
    end
  else
    while i + 3 < n
      cw_fill_rect(x + runs[i], y + runs[i + 1], runs[i + 2], runs[i + 3], color)
      i = i + 4
    end
  end
end

def cw_text_centered(y, t, color, sc, bg)
  if sc == nil || sc <= 0
    sc = 1
  end
  var x = int((MOCK_W - cw_text_width(t, sc)) / 2)
  cw_text(x, y, t, color, sc, bg)
end

def cw_clock_text(sep, with_seconds)
  if sep == nil
    sep = ":"
  end
  if with_seconds == nil
    with_seconds = false
  end
  if with_seconds
    return string.format("%02d%s%02d%s%02d", cw_hour(), sep, cw_minute(), sep, cw_second())
  end
  return string.format("%02d%s%02d", cw_hour(), sep, cw_minute())
end

def cw_ampm()
  if mock_use_24h != 0
    return ""
  end
  if cw_is_pm()
    return "PM"
  end
  return "AM"
end

def cw_safe_height()
  return MOCK_H - 10
end

def mock_dump()
  var hexchars = "0123456789abcdef"
  var y = 0
  while y < MOCK_H
    var s = ""
    var x = 0
    while x < MOCK_W
      var c = mock_canvas[y * MOCK_W + x]
      var lo = c & 0xff
      var hi = (c >> 8) & 0xff
      s = s + hexchars[(hi >> 4) & 15] + hexchars[hi & 15]
      s = s + hexchars[(lo >> 4) & 15] + hexchars[lo & 15]
      x = x + 1
    end
    print(s)
    y = y + 1
  end
  print("END")
end
"""


def driver_source(
    hour: int,
    minute: int,
    warmup_updates: int,
    record_updates: int,
    sample_every: int,
    step_ms: int,
    use_24h: bool = True,
) -> str:
    return f"""
mock_start_h = {hour}
mock_start_m = {minute}
mock_now = 0
mock_use_24h = {1 if use_24h else 0}
setup()
var w = 0
while w < {warmup_updates}
  mock_now = mock_now + {step_ms}
  update()
  w = w + 1
end
var f = 0
while f < {record_updates}
  mock_now = mock_now + {step_ms}
  update()
  if (f % {sample_every}) == 0
    mock_dump()
  end
  f = f + 1
end
"""


def run_simulation(
    berry: Path,
    script: Path,
    font: list[tuple[int, int, int, int, int]],
    hour: int,
    minute: int,
    warmup_updates: int,
    record_updates: int,
    sample_every: int,
    step_ms: int,
    use_24h: bool = True,
) -> str:
    combined = (
        mock_berry_source(font)
        + "\n"
        + script.read_text()
        + "\n"
        + driver_source(hour, minute, warmup_updates, record_updates, sample_every, step_ms, use_24h)
    )
    with tempfile.NamedTemporaryFile("w", suffix=".be", delete=False) as tmp:
        tmp.write(combined)
        tmp_path = Path(tmp.name)
    try:
        proc = subprocess.run(
            [str(berry), str(tmp_path)],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
    finally:
        tmp_path.unlink(missing_ok=True)
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.exit(f"error: Berry simulation failed (exit {proc.returncode})")
    return proc.stdout


def parse_frames(stdout: str) -> list[list[list[int]]]:
    """Parse RGB565 hex dumps into frames of 64x64 RGB565 ints."""
    row_len = WIDTH * 4
    frames: list[list[list[int]]] = []
    rows: list[list[int]] = []
    for line in stdout.splitlines():
        line = line.strip()
        if line == "END":
            if len(rows) == HEIGHT:
                frames.append(rows)
            rows = []
        elif len(line) == row_len:
            rows.append([int(line[x * 4 : x * 4 + 4], 16) for x in range(WIDTH)])
    if not frames:
        sys.exit("error: simulation produced no frames")
    return frames


def rgb565_to_rgb(c: int) -> tuple[int, int, int]:
    r = ((c >> 11) & 0x1F) * 255 // 31
    g = ((c >> 5) & 0x3F) * 255 // 63
    b = (c & 0x1F) * 255 // 31
    return (r, g, b)


def write_gif(
    frames: list[list[list[int]]],
    out: Path,
    scale: int,
    frame_delay_ms: int,
) -> None:
    try:
        from PIL import Image
    except ImportError:
        sys.exit(
            "error: Pillow is required to write GIFs.\n"
            "Install it (`python3 -m pip install pillow`) or run with "
            "`uv run --with pillow python tools/preview_berry.py ...`."
        )

    colors: set[tuple[int, int, int]] = {(0, 0, 0)}
    for frame in frames:
        for row in frame:
            colors.update(rgb565_to_rgb(c) for c in row)
    palette = sorted(colors)
    if len(palette) > 256:
        sys.exit(f"error: {len(palette)} unique colors, GIF palette limit is 256")
    color_index = {c: i for i, c in enumerate(palette)}
    flat_palette: list[int] = []
    for c in palette:
        flat_palette.extend(c)
    flat_palette.extend([0] * (768 - len(flat_palette)))

    images = []
    for frame in frames:
        img = Image.new("P", (WIDTH, HEIGHT))
        img.putpalette(flat_palette)
        img.putdata([color_index[rgb565_to_rgb(c)] for row in frame for c in row])
        if scale > 1:
            img = img.resize((WIDTH * scale, HEIGHT * scale), Image.NEAREST)
        images.append(img)

    out.parent.mkdir(parents=True, exist_ok=True)
    images[0].save(
        out,
        save_all=True,
        append_images=images[1:],
        duration=frame_delay_ms,
        loop=0,
        optimize=True,
        disposal=2,
    )


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("script", nargs="?", default=str(DEFAULT_SCRIPT), help="Berry script to preview (default: scripts/station.be)")
    p.add_argument("--out", help="output GIF path (default: docs/<script>-preview.gif)")
    p.add_argument("--seconds", type=float, default=6.0, help="recorded duration in seconds (default: 6)")
    p.add_argument("--warmup-ms", type=int, default=1000, help="simulated warmup before recording (default: 1000)")
    p.add_argument("--step-ms", type=int, default=32, help="simulated frame interval (default: 32, matches HUB75 update_interval)")
    p.add_argument("--sample-every", type=int, default=2, help="record every Nth simulated frame (default: 2)")
    p.add_argument("--scale", type=int, default=4, help="GIF pixel scale factor (default: 4 -> 256x256)")
    p.add_argument("--time", default=DEFAULT_TIME, help="initial HH:MM shown by the mock clock (default: 12:34)")
    p.add_argument("--12h", dest="use_12h", action="store_true", help="use 12-hour display format in the mock clock")
    p.add_argument("--berry", help="path to a host Berry CLI binary (auto-built/cached if omitted)")
    return p.parse_args()


def main() -> None:
    args = parse_args()
    script = Path(args.script)
    if not script.is_absolute():
        script = (Path.cwd() / script).resolve()
    if not script.is_file():
        sys.exit(f"error: script not found: {script}")

    try:
        hour, minute = (int(part) for part in args.time.split(":"))
    except ValueError:
        sys.exit("error: --time must be HH:MM")
    if not (0 <= hour < 24 and 0 <= minute < 60):
        sys.exit("error: --time must be HH:MM (00:00..23:59)")

    if args.sample_every < 1 or args.step_ms < 1 or args.scale < 1 or args.seconds <= 0:
        sys.exit("error: --sample-every, --step-ms, --scale and --seconds must be positive")

    recorded_delay_ms = args.step_ms * args.sample_every
    sample_count = max(1, round(args.seconds * 1000 / recorded_delay_ms))
    record_updates = sample_count * args.sample_every
    warmup_updates = max(0, round(args.warmup_ms / args.step_ms))

    font = parse_ascii_font()
    berry = build_berry_binary(ROOT, args.berry)
    stdout = run_simulation(
        berry,
        script,
        font,
        hour,
        minute,
        warmup_updates,
        record_updates,
        args.sample_every,
        args.step_ms,
        use_24h=not args.use_12h,
    )
    frames = parse_frames(stdout)

    out = Path(args.out) if args.out else ROOT / "docs" / f"{script.stem}-preview.gif"
    if not out.is_absolute():
        out = (Path.cwd() / out).resolve()
    write_gif(frames, out, args.scale, recorded_delay_ms)
    print(
        f"wrote {out} ({len(frames)} frames, {recorded_delay_ms} ms/frame, "
        f"{WIDTH * args.scale}x{HEIGHT * args.scale}, {out.stat().st_size} bytes)"
    )


if __name__ == "__main__":
    main()
