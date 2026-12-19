# Caleidoscópio clockface in Berry.
# Requires the Clockwise script API: cw_* drawing helpers and time getters.
#
# A vivid 8-fold mirrored kaleidoscope drawn as 32x32 2x2-pixel blocks.  In
# setup() every block is folded into one 45-degree wedge (u >= v >= 0) and
# reduced to three precomputed phase indices: radial rings, folded angular
# petals and diamond-grid coordinate.  Each frame only shifts those indices
# with clamped dt, quantizes them into stained-glass cells and paints dark
# leaded outlines: concentric rings, 16 radial wedges and diamond facets that
# slowly expand, rotate and shift hues.  The time is a small size-1 HH:MM in a
# discreet dark central medallion with a blinking colon, plus a tiny orbiting
# seconds dot.

import math
import string

var BLOCK_N = 32
var BLOCKS = 1024
var LUT_N = 128
var LUT_MASK = 127
var PI = 3.14159265
var TWO_PI = 6.2831853

# Cyclic rainbow/neon palette anchors: [position 0..1, r, g, b].
var PAL_ANCHORS = [
  [0.000, 255, 24, 72],
  [0.125, 255, 128, 18],
  [0.250, 255, 232, 48],
  [0.375, 110, 255, 84],
  [0.500, 24, 236, 224],
  [0.625, 48, 118, 255],
  [0.750, 138, 64, 255],
  [0.875, 255, 46, 196],
  [1.000, 255, 24, 72],
]

var pal = []

# Per-block precomputed phase indices (all non-negative, masked when used).
var ring_i = []
var diamond_i = []
var arm_i = []

var anim_ms = 0
var last_ms = 0

var med_bg = 0
var med_border = 0
var med_text = 0
var dot_color = 0
var line_color = 0


def build_palette()
  var out = []
  var seg = 0
  var last_seg = size(PAL_ANCHORS) - 2
  var i = 0
  while i < LUT_N
    var t = i / real(LUT_N)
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
    out.push(cw_rgb(r, g, b))
    i = i + 1
  end
  return out
end

def build_tables()
  # Folded-quarter lookup table: only 16x16 entries (index = iu*16+iv,
  # iu >= iv), shared by all four mirrored quadrants. Much smaller than
  # 32x32 per-block lists, which exhaust the ESP32 heap.
  ring_i = []
  diamond_i = []
  arm_i = []
  var iu = 0
  while iu < 16
    var ax = iu * 2 + 1
    var iv = 0
    while iv < 16
      var ay = iv * 2 + 1
      var u = ax
      var v = ay
      if v > u
        var tmp = u
        u = v
        v = tmp
      end
      var radius = math.sqrt(ax * ax + ay * ay)
      var theta = math.atan2(v, u)  # 0..pi/4 inside the folded wedge
      ring_i.push(int(radius * 2.5) & LUT_MASK)
      diamond_i.push(int((u + v) * 2.0) & LUT_MASK)
      arm_i.push(int(theta / (PI * 0.25) * 32.0) & 31)
      iv = iv + 1
    end
    iu = iu + 1
  end
end

def setup()
  pal = build_palette()
  build_tables()

  med_bg = cw_rgb(3, 5, 14)
  med_border = cw_rgb(66, 96, 138)
  med_text = cw_rgb(238, 244, 255)
  dot_color = cw_rgb(212, 228, 255)
  line_color = cw_rgb(3, 5, 14)

  anim_ms = 0
  last_ms = cw_millis()
  cw_clear(0x0000)
end

def draw_kaleidoscope()
  var ph_r = int(anim_ms * 0.006) & LUT_MASK
  var ph_d = int(anim_ms * 0.005) & LUT_MASK
  var ph_a = int(anim_ms * 0.008) & 31
  var hue = int(anim_ms * 0.0035) & LUT_MASK

  var pl = pal
  var r1 = ring_i
  var dm = diamond_i
  var ar = arm_i

  var by = 0
  var y = 0
  while y < 64
    var dy = by * 2 - 31
    var ay = dy
    if ay < 0
      ay = -ay
    end
    var iy = (ay - 1) >> 1
    var bx = 0
    var x = 0
    while x < 64
      var dx = bx * 2 - 31
      var ax = dx
      if ax < 0
        ax = -ax
      end
      var ix = (ax - 1) >> 1
      var iu = ix
      var iv = iy
      if iv > iu
        var tmp = iu
        iu = iv
        iv = tmp
      end
      var ti = (iu << 4) | iv
      var rp = (r1[ti] + ph_r) & LUT_MASK
      var ap = (ar[ti] + ph_a) & 31
      var dp = (dm[ti] + ph_d) & LUT_MASK
      var cr = rp >> 4
      var ca = ap >> 4
      var cd = dp >> 5
      var col = pl[(cr * 19 + ca * 37 + cd * 53 + hue) & LUT_MASK]
      # Dark ring, spoke and diamond-grid contours turn the interference into
      # leaded-glass kaleidoscope wedges/rings while the interior colors flow.
      if (rp & 15) < 2 || (ap & 15) < 2 || (dp & 31) < 2
        col = line_color
      end
      cw_fill_rect(x, y, 2, 2, col)
      bx = bx + 1
      x = x + 2
    end
    by = by + 1
    y = y + 2
  end
end

# Bold 5x7 medallion digits (2px vertical stems, solid bars).
var KAL_DIGITS = [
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

def draw_kal_digit(x, y, d, col)
  var rows = KAL_DIGITS[d]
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
        cw_fill_rect(x + s0, y + r, c - s0, 1, col)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def draw_clock(now)
  # Chamfered stained-glass medallion centered on the pattern.
  cw_fill_rect(16, 25, 32, 1, med_bg)
  cw_fill_rect(15, 26, 34, 1, med_bg)
  cw_fill_rect(14, 27, 36, 9, med_bg)
  cw_fill_rect(15, 36, 34, 1, med_bg)
  cw_fill_rect(16, 37, 32, 1, med_bg)
  cw_fill_rect(16, 25, 32, 1, med_border)
  cw_fill_rect(16, 37, 32, 1, med_border)
  cw_pixel(15, 26, med_border)
  cw_pixel(48, 26, med_border)
  cw_fill_rect(14, 27, 1, 9, med_border)
  cw_fill_rect(49, 27, 1, 9, med_border)
  cw_pixel(15, 36, med_border)
  cw_pixel(48, 36, med_border)

  # Tiny cycling jewel pixels flanking the time (ties back to the glass).
  var gi = (int(anim_ms * 0.007) + 20) & LUT_MASK
  cw_fill_rect(16, 30, 2, 2, pal[gi])
  cw_fill_rect(46, 30, 2, 2, pal[(gi + 64) & LUT_MASK])

  var hh = cw_hour()
  var mm = cw_minute()
  draw_kal_digit(19, 28, int(hh / 10), med_text)
  draw_kal_digit(25, 28, hh % 10, med_text)
  var ccol = cw_rgb(104, 80, 48)
  if (now % 1000) < 500
    ccol = cw_rgb(255, 212, 128)
  end
  cw_fill_rect(31, 29, 2, 2, ccol)
  cw_fill_rect(31, 32, 2, 2, ccol)
  draw_kal_digit(34, 28, int(mm / 10), med_text)
  draw_kal_digit(40, 28, mm % 10, med_text)

  # Subtle 2x2 seconds bead orbiting near the outer edge.
  var sec = cw_second() + (now % 1000) / 1000.0
  var ang = sec * TWO_PI / 60.0 - PI * 0.5
  var dx = int(31.5 + math.cos(ang) * 27.0)
  var dy = int(31.5 + math.sin(ang) * 27.0)
  if dx < 0
    dx = 0
  elif dx > 62
    dx = 62
  end
  if dy < 0
    dy = 0
  elif dy > 62
    dy = 62
  end
  cw_fill_rect(dx, dy, 2, 2, dot_color)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 2000 || dt < 0
    dt = 33
  end
  last_ms = now
  anim_ms = anim_ms + dt

  draw_kaleidoscope()
  draw_clock(now)
end
