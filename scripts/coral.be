# Gray-Scott reaction-diffusion coral reef clockface in Berry.
#
# A 32x32 logical simulation is rendered as 2x2 pixel blocks.  Each update()
# frame advances a couple of logical rows of one full simulation step, so the
# Berry VM stays responsive at ~30 fps on the ESP32 while the reef keeps
# evolving.  Feed and kill rates drift slowly on independent sine waves to walk
# the pattern through coral, maze and bubble morphologies; a low-energy or
# washed-out field is automatically re-seeded.  B concentration is mapped
# through a compact precomputed palette (deep navy -> violet/magenta ->
# coral/orange -> cream) via a 256-entry nonlinear lookup table.  A dark clock
# patch in the top-left keeps HH:MM readable over the reef.

import math
import string

var N = 32
var CELLS = 1024
var ROWS_PER_FRAME = 2
var DA = 1.0
var DB = 0.5
var DT = 0.7
var PAL_SIZE = 48
var PAL_MAX = 47
var TAU = 6.283185307179586

# Palette stops: [position 0..1, r, g, b].
var PAL_ANCHORS = [
  [0.00, 2, 4, 16],
  [0.18, 18, 4, 52],
  [0.34, 78, 8, 104],
  [0.50, 168, 20, 110],
  [0.64, 235, 54, 82],
  [0.78, 255, 116, 44],
  [0.89, 255, 176, 64],
  [0.96, 255, 224, 142],
  [1.00, 255, 244, 200],
]

var pal = []
var lut = []
var A = []
var B = []
var nA = []
var nB = []
var sim_row = 0
var step_sum = 0.0
var step_sum2 = 0.0
var phase_f = 0.0
var phase_k = 0.0
var feed = 0.0625
var kill = 0.0638
var last_ms = 0

var clock_bg = 0
var clock_border = 0
var clock_text = 0

def rgb(r, g, b)
  return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
end

def build_palette()
  var out = []
  var seg = 0
  var last_seg = size(PAL_ANCHORS) - 2
  var i = 0
  while i < PAL_SIZE
    var t = i / 47.0
    while seg < last_seg && t >= PAL_ANCHORS[seg + 1][0]
      seg = seg + 1
    end
    var p0 = PAL_ANCHORS[seg]
    var p1 = PAL_ANCHORS[seg + 1]
    var span = p1[0] - p0[0]
    var f = 0.0
    if span > 0.0
      f = (t - p0[0]) / span
    end
    var r = int(p0[1] + (p1[1] - p0[1]) * f + 0.5)
    var g = int(p0[2] + (p1[2] - p0[2]) * f + 0.5)
    var b = int(p0[3] + (p1[3] - p0[3]) * f + 0.5)
    out.push(rgb(r, g, b))
    i = i + 1
  end
  return out
end

def build_lut()
  # Gamma-compress B so both newly seeded highs and mature lows stay visible.
  var out = []
  var q = 0
  while q < 256
    var t = math.sqrt((q / 255.0) / 0.85)
    if t > 1.0
      t = 1.0
    end
    out.push(pal[int(t * PAL_MAX + 0.5)])
    q = q + 1
  end
  return out
end

def seed_blob(cx, cy, r, av, bv)
  var rr = r * r
  var dy = -r
  while dy <= r
    var dx = -r
    while dx <= r
      if dx * dx + dy * dy <= rr
        var yy = (cy + dy) & 31
        var xx = (cx + dx) & 31
        var idx = (yy << 5) + xx
        A[idx] = av
        B[idx] = bv
      end
      dx = dx + 1
    end
    dy = dy + 1
  end
end

def seed_field()
  # Curvy maze-like reef patches at intermediate concentrations, plus a few
  # random blobs so each activation starts a little differently.
  var p1 = cw_random(628) * 0.01
  var p2 = cw_random(628) * 0.01
  var y = 0
  while y < N
    var sy = math.sin(y * 0.42)
    var sx = math.sin(y * 0.31)
    var x = 0
    var base = y << 5
    while x < N
      var v = math.sin(x * 0.5 + sy * 1.8 + p1) + math.sin(y * 0.58 + sx * 1.6 + p2)
      if v < 0.0
        v = -v
      end
      if v < 0.42
        A[base + x] = 0.55
        B[base + x] = 0.35
      end
      x = x + 1
    end
    y = y + 1
  end
  var k = 0
  while k < 3
    seed_blob(cw_random(32), cw_random(32), 2, 0.55, 0.35)
    k = k + 1
  end
end

def setup()
  pal = build_palette()
  lut = build_lut()
  clock_bg = rgb(3, 5, 16)
  clock_border = rgb(252, 154, 90)
  clock_text = rgb(255, 238, 190)

  A = []
  B = []
  nA = []
  nB = []
  var i = 0
  while i < CELLS
    A.push(1.0)
    B.push(0.0)
    nA.push(1.0)
    nB.push(0.0)
    i = i + 1
  end
  seed_field()

  sim_row = 0
  step_sum = 0.0
  step_sum2 = 0.0
  phase_f = 0.0
  phase_k = 0.0
  feed = 0.0625
  kill = 0.0638
  last_ms = cw_millis()
  cw_clear(pal[0])
end

# Bold 5x7 reef-plate digits for the chamfered tide-glass clock.
var CORAL_DIGITS = [
  [31, 27, 27, 27, 27, 27, 31],   # 0
  [ 6, 14,  6,  6,  6,  6, 15],   # 1
  [31,  3,  3, 31, 24, 24, 31],   # 2
  [31,  3,  3, 31,  3,  3, 31],   # 3
  [27, 27, 27, 31,  3,  3,  3],   # 4
  [31, 24, 24, 31,  3,  3, 31],   # 5
  [31, 24, 24, 31, 27, 27, 31],   # 6
  [31,  3,  3,  6,  6, 12, 12],   # 7
  [31, 27, 27, 31, 27, 27, 31],   # 8
  [31, 27, 27, 31,  3,  3, 31]    # 9
]

def draw_coral_digit(x, y, d, col, shadow)
  var rows = CORAL_DIGITS[d]
  var r = 0
  while r < 7
    var bits = rows[r]
    var c = 0
    while c < 5
      if ((bits >> (4 - c)) & 1) != 0
        var s0 = c
        while c < 5 && ((bits >> (4 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + s0 + 1, y + r + 1, c - s0, 1, shadow)
      else
        c = c + 1
      end
    end
    c = 0
    while c < 5
      if ((bits >> (4 - c)) & 1) != 0
        var m0 = c
        while c < 5 && ((bits >> (4 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + m0, y + r, c - m0, 1, col)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def draw_clock(now)
  # Chamfered tide-glass plate (34x11, top-left) with warm coral/gold rim.
  cw_fill_rect(3, 1, 30, 1, clock_bg)
  cw_fill_rect(2, 2, 32, 1, clock_bg)
  cw_fill_rect(1, 3, 34, 7, clock_bg)
  cw_fill_rect(2, 10, 32, 1, clock_bg)
  cw_fill_rect(3, 11, 30, 1, clock_bg)
  cw_fill_rect(3, 1, 30, 1, clock_border)
  cw_fill_rect(3, 11, 30, 1, clock_border)
  cw_pixel(2, 2, clock_border)
  cw_pixel(33, 2, clock_border)
  cw_fill_rect(1, 3, 1, 7, clock_border)
  cw_fill_rect(34, 3, 1, 7, clock_border)
  cw_pixel(2, 10, clock_border)
  cw_pixel(33, 10, clock_border)

  var hh = cw_hour()
  var mm = cw_minute()
  var sh = cw_rgb(148, 36, 72)
  draw_coral_digit(5, 3, int(hh / 10), clock_text, sh)
  draw_coral_digit(11, 3, hh % 10, clock_text, sh)
  var ccol = cw_rgb(136, 86, 60)
  if (now % 1000) < 500
    ccol = clock_text
  end
  cw_fill_rect(17, 4, 2, 2, ccol)
  cw_fill_rect(17, 7, 2, 2, ccol)
  draw_coral_digit(20, 3, int(mm / 10), clock_text, sh)
  draw_coral_digit(26, 3, mm % 10, clock_text, sh)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 2000 || dt < 0
    dt = 33
  end
  last_ms = now

  # Slow parameter drift; wrapping keeps math.sin accurate over long uptimes.
  phase_f = phase_f + dt * 0.000011
  phase_k = phase_k + dt * 0.000007
  if phase_f > TAU
    phase_f = phase_f - TAU
  end
  if phase_k > TAU
    phase_k = phase_k - TAU
  end
  feed = 0.0625 + 0.0115 * math.sin(phase_f)
  kill = 0.0625 + 0.0015 * math.sin(phase_k + 1.0)
  var fk = feed + kill

  # Advance the incremental Gray-Scott sweep (2 logical rows per frame).
  var rows = 0
  while rows < ROWS_PER_FRAME
    var y = sim_row
    var yb = y << 5
    var ym = ((y - 1) & 31) << 5
    var yp = ((y + 1) & 31) << 5
    var x = 0
    while x < N
      var xm = (x - 1) & 31
      var xp = (x + 1) & 31
      var idx = yb + x
      var a = A[idx]
      var b = B[idx]

      var lapA = (A[yb + xm] + A[yb + xp] + A[ym + x] + A[yp + x]) * 0.2 + (A[ym + xm] + A[ym + xp] + A[yp + xm] + A[yp + xp]) * 0.05 - a
      var lapB = (B[yb + xm] + B[yb + xp] + B[ym + x] + B[yp + x]) * 0.2 + (B[ym + xm] + B[ym + xp] + B[yp + xm] + B[yp + xp]) * 0.05 - b

      var ab2 = a * b * b
      var na = a + (DA * lapA - ab2 + feed * (1.0 - a)) * DT
      var nb = b + (DB * lapB + ab2 - fk * b) * DT
      if na < 0.0
        na = 0.0
      elif na > 1.0
        na = 1.0
      end
      if nb < 0.0
        nb = 0.0
      elif nb > 1.0
        nb = 1.0
      end
      nA[idx] = na
      nB[idx] = nb
      step_sum = step_sum + nb
      step_sum2 = step_sum2 + nb * nb

      x = x + 1
    end

    sim_row = sim_row + 1
    if sim_row >= N
      sim_row = 0
      var tmpA = A
      A = nA
      nA = tmpA
      var tmpB = B
      B = nB
      nB = tmpB
      var mean = step_sum / 1024.0
      var variance = step_sum2 / 1024.0 - mean * mean
      if mean < 0.02 || variance < 0.0015
        seed_blob(cw_random(32), cw_random(32), 2, 0.25, 1.0)
        seed_blob(cw_random(32), cw_random(32), 1, 0.25, 1.0)
      end
      step_sum = 0.0
      step_sum2 = 0.0
    end

    rows = rows + 1
  end

  # Render B concentration as 2x2 blocks through the nonlinear color LUT.
  var by = 0
  var gy = 0
  while gy < N
    var bx = 0
    var gx = 0
    var base = gy << 5
    while gx < N
      var qi = int(B[base + gx] * 255.0)
      if qi > 255
        qi = 255
      end
      cw_fill_rect(bx, by, 2, 2, lut[qi])
      gx = gx + 1
      bx = bx + 2
    end
    gy = gy + 1
    by = by + 2
  end

  draw_clock(now)
end
