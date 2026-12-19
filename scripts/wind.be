# Wind streak field clockface in Berry.
#
# A lightweight particle flow field with persistent fading trails.  150
# particles ride a time-evolving, divergence-free (curl) streamfunction plus a
# gentle eastward drift so the streams curve into moving swirls instead of just
# closing into loops.  The field is evaluated from a 64-entry cosine LUT (no
# trig per particle/frame), and particle motion is scaled by the measured frame
# delta.  Particles wrap at the edges and respawn after a 3-6 s lifetime so the
# discrete 32x32 grid advection never settles into a few attractor channels.
#
# Trails live in a 32x32 intensity buffer (each cell drawn as a 2x2 block),
# which keeps the per-frame redraw at ~1024 block rects -- the same budget as
# scripts/mandelbrot.be and fast enough for Berry on the ESP32.  Each update
# fades the buffer, refreshes cells occupied by particles, then renders via a
# quantized 64-entry palette: deep indigo -> blue -> cyan -> violet ->
# magenta -> warm white.  A compact dark clock card at top-center shows HH:MM
# with a thin border and a small 1px seconds progress accent.

import math
import string

var GRID = 32
var CELLS = 1024
var NPART = 100
var PAL_SIZE = 64
var LUT_SIZE = 64
var LUT_MASK = 63

# Trail fade per frame: longer-lived trails turn scattered particles into
# smooth aurora-like streamlines.
var FADE_NUM = 244

# Flow speed scale (blocks/sec per unit of streamfunction gradient).
var VEL_SCALE = 2.4

# Curated aurora palette: deep indigo -> cobalt -> teal -> aqua -> ice
# lavender -> white (no hot magenta/red speckle).
var PAL_ANCHORS = [
  [0.00, 2, 4, 14],
  [0.12, 4, 10, 34],
  [0.28, 8, 28, 88],
  [0.44, 8, 82, 166],
  [0.58, 0, 148, 204],
  [0.70, 26, 206, 222],
  [0.80, 116, 198, 244],
  [0.89, 168, 162, 250],
  [0.96, 232, 220, 255],
  [1.00, 252, 250, 255],
]

var trails = []
var px = []
var py = []
var age = []
var life = []
var idx1 = []
var idx2 = []
var cos_lut = []
var pal = []

var clock_bg = 0
var clock_border = 0
var clock_text = 0
var bar_bg = 0
var bar_fill = 0

var last_ms = 0

def rgb(r, g, b)
  return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
end

def build_palette()
  var out = []
  var seg = 0
  var last_seg = size(PAL_ANCHORS) - 2
  var i = 0
  while i < PAL_SIZE
    var t = i / 63.0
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

def setup()
  pal = build_palette()
  clock_bg = rgb(3, 6, 18)
  clock_border = rgb(56, 96, 158)
  clock_text = rgb(232, 246, 255)
  bar_bg = rgb(18, 38, 72)
  bar_fill = rgb(0, 215, 224)

  # Cosine LUT (64 entries = one full turn); cosine is all curl needs.
  cos_lut = []
  var i = 0
  while i < LUT_SIZE
    cos_lut.push(math.cos(i * 6.283185307179586 / 64.0))
    i = i + 1
  end

  # Spatial phase base for the two streamfunction waves at each grid cell.
  # psi = sin(4x + 3y - ph1) + 0.65 * sin(-3x + 4y - ph2)
  idx1 = []
  idx2 = []
  var y = 0
  while y < GRID
    var x = 0
    while x < GRID
      idx1.push((x * 4 + y * 3) & LUT_MASK)
      idx2.push((y * 4 + 128 - x * 3) & LUT_MASK)
      x = x + 1
    end
    y = y + 1
  end

  trails = []
  i = 0
  while i < CELLS
    trails.push(0)
    i = i + 1
  end

  # Low-discrepancy initial positions with a small random jitter so streams
  # start evenly spread without an obvious lattice.
  px = []
  py = []
  age = []
  life = []
  i = 0
  while i < NPART
    var fx = i * 0.7548776662
    fx = fx - math.floor(fx)
    var fy = i * 0.5698402909
    fy = fy - math.floor(fy)
    var sx = fx * 32.0 + cw_random(100) * 0.0025
    var sy = fy * 32.0 + cw_random(100) * 0.0025
    if sx >= 32.0
      sx = sx - 32.0
    end
    if sy >= 32.0
      sy = sy - 32.0
    end
    px.push(sx)
    py.push(sy)
    age.push(cw_random(3000))
    life.push(3000 + cw_random(3000))
    i = i + 1
  end

  last_ms = cw_millis()
  cw_clear(pal[0])
end

# Slim 3x7 technical digits for the airy wind clock capsule.
var WIND_DIGITS = [
  [7, 5, 5, 5, 5, 5, 7],   # 0
  [2, 6, 2, 2, 2, 2, 7],   # 1
  [7, 1, 1, 2, 4, 4, 7],   # 2
  [7, 1, 1, 3, 1, 1, 7],   # 3
  [5, 5, 5, 7, 1, 1, 1],   # 4
  [7, 4, 4, 7, 1, 1, 7],   # 5
  [7, 4, 4, 7, 5, 5, 7],   # 6
  [7, 1, 1, 2, 2, 2, 2],   # 7
  [7, 5, 5, 7, 5, 5, 7],   # 8
  [7, 5, 5, 7, 1, 1, 7]    # 9
]

def draw_wind_digit(x, y, d, col, shadow)
  var rows = WIND_DIGITS[d]
  var r = 0
  while r < 7
    var bits = rows[r]
    var c = 0
    while c < 3
      if ((bits >> (2 - c)) & 1) != 0
        cw_pixel(x + c + 1, y + r + 1, shadow)
      end
      c = c + 1
    end
    c = 0
    while c < 3
      if ((bits >> (2 - c)) & 1) != 0
        cw_pixel(x + c, y + r, col)
      end
      c = c + 1
    end
    r = r + 1
  end
end

def draw_clock(now)
  # Sleek chamfered capsule centered near the top (x 16..47, y 2..13).
  cw_fill_rect(18, 2, 28, 1, clock_bg)
  cw_fill_rect(17, 3, 30, 1, clock_bg)
  cw_fill_rect(16, 4, 32, 8, clock_bg)
  cw_fill_rect(17, 12, 30, 1, clock_bg)
  cw_fill_rect(18, 13, 28, 1, clock_bg)
  cw_fill_rect(18, 2, 28, 1, clock_border)
  cw_fill_rect(18, 13, 28, 1, clock_border)
  cw_pixel(17, 3, clock_border)
  cw_pixel(46, 3, clock_border)
  cw_fill_rect(16, 4, 1, 8, clock_border)
  cw_fill_rect(47, 4, 1, 8, clock_border)
  cw_pixel(17, 12, clock_border)
  cw_pixel(46, 12, clock_border)

  var shadow = rgb(18, 46, 88)
  var hh = cw_hour()
  var mm = cw_minute()
  draw_wind_digit(21, 4, int(hh / 10), clock_text, shadow)
  draw_wind_digit(26, 4, hh % 10, clock_text, shadow)
  var ccol = bar_bg
  if (now % 1000) < 500
    ccol = bar_fill
  end
  cw_fill_rect(31, 5, 2, 2, ccol)
  cw_fill_rect(31, 8, 2, 2, ccol)
  draw_wind_digit(35, 4, int(mm / 10), clock_text, shadow)
  draw_wind_digit(40, 4, mm % 10, clock_text, shadow)

  # Thin cyan seconds progress accent along the bottom inside the capsule.
  cw_fill_rect(20, 12, 24, 1, bar_bg)
  var sec = cw_second()
  var fill = int(sec * 24 / 60)
  if fill > 0
    cw_fill_rect(20, 12, fill, 1, bar_fill)
  end
end

def update()
  var now = cw_millis()
  var dt_ms = now - last_ms
  if dt_ms < 8 || dt_ms > 120
    dt_ms = 32
  end
  last_ms = now
  var dt = dt_ms / 1000.0

  # Slow time evolution of the streamfunction phases.
  var ph1 = int(now * 0.009) & LUT_MASK
  var ph2 = (int(now * 0.006) + 17) & LUT_MASK

  # 1. Fade all trails.
  var i = 0
  while i < CELLS
    var v = trails[i]
    if v > 0
      trails[i] = (v * FADE_NUM) >> 8
    end
    i = i + 1
  end

  # 2. Advect particles through the curl field and refresh their cells.
  i = 0
  while i < NPART
    var x = px[i]
    var y = py[i]
    var ix = 0
    var iy = 0
    var a = age[i] + dt_ms
    if a >= life[i]
      # Respawn stale particles so the field stays evenly populated even
      # where the discrete grid advection creates slow attractor channels.
      x = cw_random(32000) * 0.001
      y = cw_random(32000) * 0.001
      a = 0
      life[i] = 3000 + cw_random(3000)
    else
      ix = int(x)
      iy = int(y)
      var cell = (iy << 5) + ix
      var u1 = (idx1[cell] + 64 - ph1) & LUT_MASK
      var u2 = (idx2[cell] + 64 - ph2) & LUT_MASK
      var c1 = cos_lut[u1]
      var c2 = cos_lut[u2]
      # Curl of the streamfunction: vx = -dpsi/dy, vy = dpsi/dx, plus a
      # gentle eastward drift so streams cross the field instead of looping.
      var vx = -(3.0 * c1 + 2.6 * c2) * VEL_SCALE + 1.4
      var vy = (4.0 * c1 - 1.95 * c2) * VEL_SCALE
      x = x + vx * dt
      y = y + vy * dt
      while x < 0.0
        x = x + 32.0
      end
      while x >= 32.0
        x = x - 32.0
      end
      while y < 0.0
        y = y + 32.0
      end
      while y >= 32.0
        y = y - 32.0
      end
    end
    age[i] = a
    px[i] = x
    py[i] = y
    ix = int(x)
    iy = int(y)
    trails[(iy << 5) + ix] = 255
    i = i + 1
  end

  # 3. Render the 32x32 trail buffer as 2x2 blocks with palette LUT.
  cw_clear(pal[0])
  var gy = 0
  var pos = 0
  while gy < GRID
    var gx = 0
    while gx < GRID
      var tv = trails[pos]
      if tv > 0
        var qv = tv >> 2
        var lev = (qv * qv) / 63
        if lev > 0
          cw_fill_rect(gx << 1, gy << 1, 2, 2, pal[lev])
        end
      end
      pos = pos + 1
      gx = gx + 1
    end
    gy = gy + 1
  end

  # 4. Clock card on top.
  draw_clock(now)
end
