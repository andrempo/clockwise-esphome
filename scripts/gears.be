# Analog watchmaker / exposed gears clockface in Berry.
#
# A small brass pocket-watch dial (18-tooth seconds ring) sits among a train of
# larger interlocking gears (copper, steel, brass) and pinions that dominate
# the dark wooden cabinet. Accurate hour, minute and smooth-sweep second hands
# cross the compact dial face, while a copper pendulum swings once per two
# seconds on the right. Warm brass/copper/steel palette.
import math

var PI = 3.14159265
var SIN_T = []
var COS_T = []
var MARKERS = []
var last_ms = 0
var last_sec = -1
var sec_frac = 0.0

# Palette (initialized in setup)
var C_BG = 0
var C_BG_GRAIN = 0
var C_BG_DARK = 0
var C_FRAME = 0
var C_BRASS = 0
var C_BRASS_HI = 0
var C_BRASS_DK = 0
var C_COPPER = 0
var C_COPPER_HI = 0
var C_COPPER_DK = 0
var C_STEEL = 0
var C_STEEL_HI = 0
var C_STEEL_DK = 0
var C_DIAL = 0
var C_TICK = 0
var C_TICK_DIM = 0
var C_HAND = 0
var C_HAND_HOUR = 0
var C_HAND_SEC = 0
var C_GLOW = 0


def round_i(v)
  return int(math.floor(v + 0.5))
end

def setup()
  C_BG = cw_rgb(22, 16, 13)
  C_BG_GRAIN = cw_rgb(32, 23, 17)
  C_BG_DARK = cw_rgb(10, 8, 8)
  C_FRAME = cw_rgb(62, 44, 28)
  C_BRASS = cw_rgb(194, 144, 54)
  C_BRASS_HI = cw_rgb(248, 206, 110)
  C_BRASS_DK = cw_rgb(112, 78, 28)
  C_COPPER = cw_rgb(194, 96, 48)
  C_COPPER_HI = cw_rgb(246, 148, 82)
  C_COPPER_DK = cw_rgb(112, 50, 24)
  C_STEEL = cw_rgb(126, 140, 156)
  C_STEEL_HI = cw_rgb(196, 208, 222)
  C_STEEL_DK = cw_rgb(62, 70, 82)
  C_DIAL = cw_rgb(14, 11, 12)
  C_TICK = cw_rgb(246, 210, 126)
  C_TICK_DIM = cw_rgb(172, 132, 68)
  C_HAND = cw_rgb(255, 240, 198)
  C_HAND_HOUR = cw_rgb(236, 202, 136)
  C_HAND_SEC = cw_rgb(255, 104, 58)
  C_GLOW = cw_rgb(255, 238, 186)

  # Precompute sin/cos for 360 integer degrees.
  SIN_T = []
  COS_T = []
  var i = 0
  while i < 360
    var rad = i * PI / 180.0
    SIN_T.push(math.sin(rad))
    COS_T.push(math.cos(rad))
    i = i + 1
  end

  # Precompute the 12 dial hour markers (x0, y0, x1, y1, cardinal).
  MARKERS = []
  var k = 0
  while k < 12
    var idx = (270 + k * 30) % 360
    var ca = COS_T[idx]
    var sa = SIN_T[idx]
    var r0 = 5.5
    var r1 = 6.5
    if k % 3 == 0
      r0 = 4.4
      r1 = 6.5
    end
    MARKERS.push([
      32 + round_i(ca * r0),
      26 + round_i(sa * r0),
      32 + round_i(ca * r1),
      26 + round_i(sa * r1),
      k % 3 == 0
    ])
    k = k + 1
  end

  last_ms = cw_millis()
  last_sec = cw_second()
  sec_frac = 0.0
  cw_clear(C_BG)
end

def draw_gear(cx, cy, rb, rt, n, angle, body_c, tooth_c, hub_c, hole_r)
  # Beveled gear: drop shadow, body, dark inner rim + highlight arc, radial
  # teeth with their own shadow, dark hub with spokes and glowing pin.
  var dark = cw_scale_color(body_c, 0.52)
  var hi = cw_scale_color(body_c, 1.28)
  cw_fill_circle(cx + 1, cy + 1, rb, C_BG_DARK)
  cw_fill_circle(cx, cy, rb, body_c)
  if rb >= 5
    cw_circle(cx, cy, rb - 2, dark)
    var ha = 204
    while ha <= 268
      var hx = cx + round_i(COS_T[ha] * (rb - 3.0))
      var hy = cy + round_i(SIN_T[ha] * (rb - 3.0))
      cw_pixel(hx, hy, hi)
      ha = ha + 12
    end
  end
  var step = 360.0 / n
  var k = 0
  while k < n
    var ai = int(angle + k * step) % 360
    if ai < 0
      ai = ai + 360
    end
    var ca = COS_T[ai]
    var sa = SIN_T[ai]
    var x0 = cx + round_i(ca * (rb - 1))
    var y0 = cy + round_i(sa * (rb - 1))
    var x1 = cx + round_i(ca * rt)
    var y1 = cy + round_i(sa * rt)
    cw_line(x0 + 1, y0 + 1, x1 + 1, y1 + 1, C_BG_DARK)
    cw_line(x0, y0, x1, y1, tooth_c)
    k = k + 1
  end
  if hole_r > 0
    cw_fill_circle(cx, cy, hole_r, C_BG_DARK)
    cw_circle(cx, cy, hole_r + 1, dark)
    var s = 0
    while s < 4
      var si = int(angle + s * 90.0) % 360
      if si < 0
        si = si + 360
      end
      var sx = cx + round_i(COS_T[si] * hole_r)
      var sy = cy + round_i(SIN_T[si] * hole_r)
      cw_line(cx, cy, sx, sy, body_c)
      cw_line(cx + 1, cy + 1, sx + 1, sy + 1, dark)
      s = s + 1
    end
  end
  cw_fill_circle(cx, cy, 1, hub_c)
  cw_pixel(cx, cy, C_GLOW)
end

def draw_background()
  cw_clear(C_BG)
  # Subtle wooden cabinet grain.
  cw_fill_rect(0, 6, 12, 1, C_BG_GRAIN)
  cw_fill_rect(52, 10, 12, 1, C_BG_GRAIN)
  cw_fill_rect(0, 38, 8, 1, C_BG_GRAIN)
  cw_fill_rect(0, 56, 64, 1, C_BG_GRAIN)
  # Outer brass-trimmed frame.
  cw_frame_rect(0, 0, 64, 64, C_FRAME)
  # Corner screws.
  cw_fill_rect(1, 1, 3, 3, C_BRASS_DK)
  cw_pixel(2, 2, C_BRASS_HI)
  cw_fill_rect(60, 1, 3, 3, C_BRASS_DK)
  cw_pixel(61, 2, C_BRASS_HI)
  cw_fill_rect(1, 60, 3, 3, C_BRASS_DK)
  cw_pixel(2, 61, C_BRASS_HI)
  cw_fill_rect(60, 60, 3, 3, C_BRASS_DK)
  cw_pixel(61, 61, C_BRASS_HI)
end

def draw_pendulum(sec_f)
  # One complete swing every 2 seconds, maximum deflection at whole seconds.
  var ang = 12.0 * math.cos(PI * sec_f)
  var rad = ang * PI / 180.0
  var bx = 56 + round_i(math.sin(rad) * 22.0)
  var by = 4 + round_i(math.cos(rad) * 22.0)
  # Top bracket and pivot.
  cw_fill_rect(54, 1, 5, 2, C_BRASS_DK)
  cw_fill_rect(55, 2, 3, 2, C_BRASS)
  cw_pixel(56, 4, C_GLOW)
  # Rod and weighted copper bob.
  cw_line(56, 4, bx, by, C_STEEL_HI)
  cw_fill_circle(bx, by, 3, C_COPPER)
  cw_pixel(bx - 1, by - 1, C_COPPER_HI)
  cw_pixel(bx, by, C_BRASS_HI)
  cw_pixel(bx + 1, by + 1, C_COPPER_DK)
end

def draw_thick_hand(cx, cy, ex, ey, col)
  # 2px-thick watch hand with a dark drop shadow for contrast on the dial.
  var dx = ex - cx
  var dy = ey - cy
  if dx < 0
    dx = -dx
  end
  if dy < 0
    dy = -dy
  end
  var ox = 1
  var oy = 0
  if dx > dy
    ox = 0
    oy = 1
  end
  cw_line(cx + 1, cy + 1, ex + 1, ey + 1, C_BG_DARK)
  cw_line(cx + ox + 1, cy + oy + 1, ex + ox + 1, ey + oy + 1, C_BG_DARK)
  cw_line(cx, cy, ex, ey, col)
  cw_line(cx + ox, cy + oy, ex + ox, ey + oy, col)
end

def draw_hands(cx, cy, hour_ang, min_ang, sec_ang)
  var ia = int(math.floor(hour_ang + 0.5)) % 360
  if ia < 0
    ia = ia + 360
  end
  var hx = cx + round_i(COS_T[ia] * 4.0)
  var hy = cy + round_i(SIN_T[ia] * 4.0)
  draw_thick_hand(cx, cy, hx, hy, C_HAND_HOUR)

  ia = int(math.floor(min_ang + 0.5)) % 360
  if ia < 0
    ia = ia + 360
  end
  var mx = cx + round_i(COS_T[ia] * 6.0)
  var my = cy + round_i(SIN_T[ia] * 6.0)
  draw_thick_hand(cx, cy, mx, my, C_HAND)

  ia = int(math.floor(sec_ang + 0.5)) % 360
  if ia < 0
    ia = ia + 360
  end
  var ca = COS_T[ia]
  var sa = SIN_T[ia]
  var tx = cx + round_i(ca * 7.0)
  var ty = cy + round_i(sa * 7.0)
  var bx = cx - round_i(ca * 2.5)
  var by = cy - round_i(sa * 2.5)
  cw_line(cx + 1, cy + 1, tx + 1, ty + 1, C_BG_DARK)
  cw_line(cx + 1, cy + 1, bx + 1, by + 1, C_BG_DARK)
  cw_line(cx, cy, tx, ty, C_HAND_SEC)
  cw_line(cx, cy, bx, by, C_HAND_SEC)
  cw_pixel(tx, ty, C_GLOW)
end

def draw_dial(ring_ang, hour_ang, min_ang, sec_ang)
  var cx = 32
  var cy = 26
  # Compact 18-tooth brass ring gear around the small pocket-watch dial.
  cw_fill_circle(cx, cy, 9, C_BRASS)
  var step = 20.0
  var k = 0
  while k < 18
    var ai = int(ring_ang + k * step) % 360
    if ai < 0
      ai = ai + 360
    end
    var ca = COS_T[ai]
    var sa = SIN_T[ai]
    var x0 = cx + round_i(ca * 9.0)
    var y0 = cy + round_i(sa * 9.0)
    var x1 = cx + round_i(ca * 12.0)
    var y1 = cy + round_i(sa * 12.0)
    cw_line(x0, y0, x1, y1, C_BRASS_HI)
    k = k + 1
  end
  # Dark enamel dial face, bright inner bezel and a tiny upper-left crystal glint.
  cw_fill_circle(cx, cy, 7, C_DIAL)
  cw_fill_circle(cx, cy, 5, C_BG_DARK)
  cw_circle(cx, cy, 7, C_BRASS_HI)
  cw_pixel(cx - 4, cy - 4, C_BRASS_HI)
  cw_pixel(cx - 5, cy - 2, C_BRASS)
  cw_pixel(cx - 2, cy - 5, C_BRASS)
  # Hour markers.
  var m = 0
  while m < size(MARKERS)
    var mk = MARKERS[m]
    if mk[4]
      cw_line(mk[0], mk[1], mk[2], mk[3], C_TICK)
    else
      cw_line(mk[0], mk[1], mk[2], mk[3], C_TICK_DIM)
    end
    m = m + 1
  end
  # Hands and brass hub.
  draw_hands(cx, cy, hour_ang, min_ang, sec_ang)
  cw_fill_circle(cx, cy, 1, C_BRASS_DK)
  cw_pixel(cx, cy, C_GLOW)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now
  var hh = cw_hour24()
  var mm = cw_minute()
  var ss = cw_second()
  # Smooth sub-second phase, resynced whenever the RTC second ticks.
  if ss != last_sec
    last_sec = ss
    sec_frac = 0.0
  else
    sec_frac = sec_frac + dt / 1000.0
    if sec_frac >= 0.999
      sec_frac = 0.999
    end
  end
  var sec_f = ss + sec_frac
  if sec_f >= 60.0
    sec_f = sec_f - 60.0
  end

  var min_f = mm + sec_f / 60.0
  var hour_f = (hh % 12) + min_f / 60.0
  var hour_ang = hour_f * 30.0 - 90.0
  var min_ang = min_f * 6.0 - 90.0
  var sec_ang = sec_f * 6.0 - 90.0

  # Meshed gear train driven by the small 18-tooth seconds ring of the dial.
  # Angular speeds follow tooth ratios (opposite rotation across each mesh).
  var ring_ang = sec_f * 6.0
  var left_ang = -1.125 * ring_ang + 15.0
  var bottom_ang = -1.0 * ring_ang + 11.25
  var right_ang = 1.0 * ring_ang + 7.0
  var tl_ang = 1.5 * ring_ang + 9.0
  var tc_ang = -1.8 * ring_ang + 4.0

  draw_background()

  # Larger gears and pinions dominate the cabinet around the small dial.
  draw_gear(10, 10, 4, 7.5, 12, tl_ang,
    C_STEEL, C_STEEL_HI, C_BRASS_HI, 2)
  draw_gear(33, 8, 3, 6.5, 10, tc_ang,
    C_COPPER, C_COPPER_HI, C_BRASS_HI, 1)
  draw_gear(11, 26, 7, 11.0, 16, left_ang,
    C_COPPER, C_COPPER_HI, C_BRASS_HI, 3)
  draw_gear(32, 48, 8, 12.5, 18, bottom_ang,
    C_STEEL, C_STEEL_HI, C_BRASS_HI, 4)
  draw_gear(51, 40, 8, 12.0, 18, right_ang,
    C_BRASS, C_BRASS_HI, C_COPPER_HI, 4)
  draw_pendulum(sec_f)
  draw_dial(ring_ang, hour_ang, min_ang, sec_ang)
end
