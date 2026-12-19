# Orb Radar clockface in Berry.
# Requires the Clockwise script API: cw_* drawing helpers and time getters.
#
# A retro-futuristic Orb Radar prop dominates the 64x64 screen: a round
# metal-bezel casing with a top button and bottom controls surrounds a dark
# green radar screen with range rings, crosshairs, range ticks and a rotating
# sweep beam with a fading trail.  Seven orange radar orbs with red stars
# orbit the screen at different radii and speeds, pulsing with an amber glow
# (and flashing brighter as the sweep passes over them).  Green radar blips
# blink around the scope.  The time is a small size-1 HH:MM LCD readout in the
# central hub with a blinking colon; casing decor extends below the radar.
#
# Performance: all trig, sweep endpoints, tick lines and bezel arcs are
# precomputed in setup().  Each frame only updates angles with clamped dt,
# paints a fixed set of block primitives, draws the sweep with precomputed
# line endpoints, and draws 7 balls from a 256-entry sin/cos table.

import math
import string

var CX = 32
var CY = 30
var TWO_PI = 6.2831853
var SWEEP_SPEED = 78.0      # table units/sec (~110 deg/sec)
var TRAIL_N = 18
var TRAIL_STEP = 2          # table units between trail rays (~2.8 deg)
var BALL_COUNT = 7

var BALL_RAD = [18.0, 15.0, 17.0, 16.0, 18.0, 15.0, 17.0]
var BALL_OMEGA = [10.0, -7.5, 8.5, -10.5, 6.5, 12.0, -8.5]
var BALL_START = [160.0, 32.0, 96.0, 224.0, 14.0, 178.0, 53.0]
var BALL_PHASE = [0, 74, 148, 222, 37, 111, 185]

var cos_tab = []
var sin_tab = []
var end_x = []
var end_y = []
var tick_lines = []
var hi_arc = []
var hi_arc2 = []
var sh_arc = []
var glint_arc = []
var bolt_pts = []
var trail_col = []
var blips = []

var ball_ang = []

var anim_ms = 0
var last_ms = 0
var sweep_ang = 0.0

var COL_BG = 0
var COL_OUTER = 0
var COL_METAL = 0
var COL_METAL_DARK = 0
var COL_METAL_HI = 0
var COL_METAL_HI2 = 0
var COL_RIM = 0
var COL_SCR_EDGE = 0
var COL_SCR_MID = 0
var COL_SCR_IN = 0
var COL_RING = 0
var COL_RING_OUT = 0
var COL_CROSS = 0
var COL_TICK = 0
var COL_BLIP = 0
var COL_BLIP_DIM = 0
var COL_GLOW_FAR = 0
var COL_GLOW_NEAR = 0
var COL_GLOW_MID = 0
var COL_GLOW_DIM = 0
var COL_BALL = 0
var COL_BALL_SH = 0
var COL_BALL_HI = 0
var COL_STAR = 0
var COL_RED_BTN = 0
var COL_RED_HI = 0
var COL_LED_GREEN = 0
var COL_HUB_FRAME = 0
var COL_HUB_HI = 0
var COL_LCD_BG = 0
var COL_LCD_TEXT = 0
var COL_GLASS = 0


def lut_idx(deg)
  return int(deg * 256.0 / 360.0 + 0.5) & 255
end

def build_lut()
  cos_tab = []
  sin_tab = []
  var i = 0
  while i < 256
    var a = i * TWO_PI / 256.0
    cos_tab.push(math.cos(a))
    sin_tab.push(math.sin(a))
    i = i + 1
  end
end

def build_sweep()
  end_x = []
  end_y = []
  var i = 0
  while i < 256
    end_x.push(int(CX + 21.4 * cos_tab[i] + 0.5))
    end_y.push(int(CY + 21.4 * sin_tab[i] + 0.5))
    i = i + 1
  end
  trail_col = []
  var k = 0
  while k < TRAIL_N
    if k == 0
      trail_col.push(cw_rgb(220, 255, 232))
    else
      var f = 1.0 - k / real(TRAIL_N - 1)
      f = f * f
      trail_col.push(cw_rgb(int(4 + 156 * f), int(14 + 226 * f), int(8 + 150 * f)))
    end
    k = k + 1
  end
end

def build_ticks()
  tick_lines = []
  var a = 0
  while a < 12
    var idx = lut_idx(a * 30)
    tick_lines.push(int(CX + 18.8 * cos_tab[idx] + 0.5))
    tick_lines.push(int(CY + 18.8 * sin_tab[idx] + 0.5))
    tick_lines.push(int(CX + 21.2 * cos_tab[idx] + 0.5))
    tick_lines.push(int(CY + 21.2 * sin_tab[idx] + 0.5))
    a = a + 1
  end
end

def build_arc(deg0, deg1, step, radius, out)
  var has_prev = false
  var px = 0
  var py = 0
  var d = deg0
  while d <= deg1
    var idx = lut_idx(d)
    var x = int(CX + radius * cos_tab[idx] + 0.5)
    var y = int(CY + radius * sin_tab[idx] + 0.5)
    if has_prev
      out.push(px)
      out.push(py)
      out.push(x)
      out.push(y)
    end
    px = x
    py = y
    has_prev = true
    d = d + step
  end
end

def build_bezel()
  hi_arc = []
  hi_arc2 = []
  sh_arc = []
  glint_arc = []
  build_arc(152, 298, 6, 25.1, hi_arc)
  build_arc(168, 252, 10, 24.0, hi_arc2)
  build_arc(4, 86, 7, 25.1, sh_arc)
  build_arc(196, 248, 8, 19.2, glint_arc)

  bolt_pts = []
  var bi = 0
  while bi < 4
    var idx = lut_idx(45 + bi * 90)
    bolt_pts.push(int(CX + 25.2 * cos_tab[idx] + 0.5))
    bolt_pts.push(int(CY + 25.2 * sin_tab[idx] + 0.5))
    bi = bi + 1
  end
end

def setup()
  COL_BG = cw_rgb(1, 4, 6)
  COL_OUTER = cw_rgb(8, 16, 20)
  COL_METAL = cw_rgb(66, 94, 100)
  COL_METAL_DARK = cw_rgb(30, 46, 52)
  COL_METAL_HI = cw_rgb(152, 190, 188)
  COL_METAL_HI2 = cw_rgb(108, 142, 146)
  COL_RIM = cw_rgb(12, 26, 28)
  COL_SCR_EDGE = cw_rgb(2, 17, 15)
  COL_SCR_MID = cw_rgb(3, 26, 22)
  COL_SCR_IN = cw_rgb(6, 38, 30)
  COL_RING = cw_rgb(18, 112, 80)
  COL_RING_OUT = cw_rgb(32, 156, 108)
  COL_CROSS = cw_rgb(14, 84, 62)
  COL_TICK = cw_rgb(86, 214, 146)
  COL_BLIP = cw_rgb(170, 255, 186)
  COL_BLIP_DIM = cw_rgb(62, 150, 92)
  COL_GLOW_FAR = cw_rgb(86, 34, 4)
  COL_GLOW_NEAR = cw_rgb(198, 90, 12)
  COL_GLOW_MID = cw_rgb(114, 46, 4)
  COL_GLOW_DIM = cw_rgb(62, 26, 2)
  COL_BALL = cw_rgb(255, 150, 22)
  COL_BALL_SH = cw_rgb(186, 74, 8)
  COL_BALL_HI = cw_rgb(255, 244, 158)
  COL_STAR = cw_rgb(255, 26, 22)
  COL_RED_BTN = cw_rgb(232, 52, 38)
  COL_RED_HI = cw_rgb(255, 168, 130)
  COL_LED_GREEN = cw_rgb(96, 255, 150)
  COL_HUB_FRAME = cw_rgb(80, 110, 114)
  COL_HUB_HI = cw_rgb(142, 178, 178)
  COL_LCD_BG = cw_rgb(2, 12, 10)
  COL_LCD_TEXT = cw_rgb(118, 228, 156)
  COL_GLASS = cw_rgb(44, 98, 76)

  build_lut()
  build_sweep()
  build_ticks()
  build_bezel()

  blips = [
    [16, 20, 900, 0],
    [46, 18, 1100, 300],
    [14, 38, 1300, 700],
    [48, 40, 1000, 500],
    [24, 12, 1500, 900],
    [41, 47, 1200, 200],
  ]

  ball_ang = []
  var i = 0
  while i < BALL_COUNT
    ball_ang.push(BALL_START[i])
    i = i + 1
  end

  anim_ms = 0
  last_ms = cw_millis()
  sweep_ang = 0.0
  cw_clear(COL_BG)
end

def draw_device()
  cw_clear(COL_BG)

  # Casing: dark outer edge, metal bezel, dark inner rim, radar screen.
  cw_fill_circle(CX, CY, 27, COL_OUTER)
  cw_fill_circle(CX, CY, 26, COL_METAL)
  cw_fill_circle(CX, CY, 23, COL_RIM)
  cw_fill_circle(CX, CY, 22, COL_SCR_EDGE)
  cw_fill_circle(CX, CY, 17, COL_SCR_MID)
  cw_fill_circle(CX, CY, 12, COL_SCR_IN)

  # Range rings and crosshairs.
  cw_circle(CX, CY, 21, COL_RING_OUT)
  cw_circle(CX, CY, 17, COL_RING)
  cw_circle(CX, CY, 12, COL_RING)
  cw_circle(CX, CY, 7, COL_RING)
  cw_line(CX - 21, CY, CX + 21, CY, COL_CROSS)
  cw_line(CX, CY - 21, CX, CY + 21, COL_CROSS)

  # Azimuth tick marks.
  var i = 0
  var nt = size(tick_lines)
  while i < nt
    cw_line(tick_lines[i], tick_lines[i + 1], tick_lines[i + 2], tick_lines[i + 3], COL_TICK)
    i = i + 4
  end

  # Metal bezel highlight and shadow arcs.
  i = 0
  nt = size(sh_arc)
  while i < nt
    cw_line(sh_arc[i], sh_arc[i + 1], sh_arc[i + 2], sh_arc[i + 3], COL_METAL_DARK)
    i = i + 4
  end
  i = 0
  nt = size(hi_arc)
  while i < nt
    cw_line(hi_arc[i], hi_arc[i + 1], hi_arc[i + 2], hi_arc[i + 3], COL_METAL_HI)
    i = i + 4
  end
  i = 0
  nt = size(hi_arc2)
  while i < nt
    cw_line(hi_arc2[i], hi_arc2[i + 1], hi_arc2[i + 2], hi_arc2[i + 3], COL_METAL_HI2)
    i = i + 4
  end

  # Bezel bolts.
  i = 0
  nt = size(bolt_pts)
  while i < nt
    var bx = bolt_pts[i]
    var by = bolt_pts[i + 1]
    cw_pixel(bx, by, COL_METAL_HI)
    cw_pixel(bx + 1, by + 1, COL_METAL_DARK)
    i = i + 2
  end

  # Top red button/stub and bottom control buttons.
  cw_fill_rect(29, 4, 6, 2, COL_METAL_DARK)
  cw_fill_rect(30, 2, 4, 2, COL_METAL_HI2)
  cw_fill_rect(30, 0, 4, 2, COL_RED_BTN)
  cw_pixel(30, 0, COL_RED_HI)

  cw_fill_rect(17, 56, 8, 4, COL_METAL_DARK)
  cw_fill_rect(18, 57, 6, 2, COL_METAL)
  cw_pixel(20, 57, COL_RED_BTN)

  cw_fill_rect(39, 56, 8, 4, COL_METAL_DARK)
  cw_fill_rect(40, 57, 6, 2, COL_METAL)
  cw_pixel(43, 57, COL_LED_GREEN)
end

def draw_sweep()
  var idx = int(sweep_ang) & 255
  var k = TRAIL_N - 1
  while k >= 0
    var ti = (idx - k * TRAIL_STEP) & 255
    cw_line(CX, CY, end_x[ti], end_y[ti], trail_col[k])
    k = k - 1
  end
end

def draw_glint()
  # Subtle CRT glass reflection arc over the radar screen content.
  var i = 0
  var nt = size(glint_arc)
  while i < nt
    cw_line(glint_arc[i], glint_arc[i + 1], glint_arc[i + 2], glint_arc[i + 3], COL_GLASS)
    i = i + 4
  end
end

def draw_blips()
  var i = 0
  while i < size(blips)
    var b = blips[i]
    var elapsed = (anim_ms + b[3]) % b[2]
    if elapsed * 4 < b[2]
      cw_pixel(b[0], b[1], COL_BLIP)
      cw_pixel(b[0] - 1, b[1], COL_BLIP_DIM)
      cw_pixel(b[0] + 1, b[1], COL_BLIP_DIM)
      cw_pixel(b[0], b[1] - 1, COL_BLIP_DIM)
      cw_pixel(b[0], b[1] + 1, COL_BLIP_DIM)
    elif elapsed * 8 < b[2]
      cw_pixel(b[0], b[1], COL_BLIP_DIM)
    end
    i = i + 1
  end
end

def draw_balls(dt)
  var pbase = int(anim_ms * 0.09)
  var sw = int(sweep_ang) & 255
  var i = 0
  while i < BALL_COUNT
    ball_ang[i] = ball_ang[i] + BALL_OMEGA[i] * dt * 0.001
    if ball_ang[i] < 0.0
      ball_ang[i] = ball_ang[i] + 256.0
    elif ball_ang[i] >= 256.0
      ball_ang[i] = ball_ang[i] - 256.0
    end

    var idx = int(ball_ang[i]) & 255
    var x = int(CX + BALL_RAD[i] * cos_tab[idx] + 0.5)
    var y = int(CY + BALL_RAD[i] * sin_tab[idx] + 0.5)

    var pulse = (sin_tab[(pbase + BALL_PHASE[i]) & 255] + 1.0) * 0.5
    var diff = (sw - idx) & 255
    if diff < 18
      var boost = (18 - diff) / 18.0
      if boost > pulse
        pulse = boost
      end
    end

    if pulse > 0.66
      cw_circle(x, y, 4, COL_GLOW_FAR)
      cw_circle(x, y, 3, COL_GLOW_NEAR)
    elif pulse > 0.3
      cw_circle(x, y, 3, COL_GLOW_MID)
    else
      cw_circle(x, y, 3, COL_GLOW_DIM)
    end

    cw_fill_circle(x, y, 2, COL_BALL)
    cw_pixel(x + 1, y + 1, COL_BALL_SH)
    cw_pixel(x + 2, y, COL_BALL_SH)
    cw_pixel(x, y + 2, COL_BALL_SH)
    cw_pixel(x, y, COL_STAR)
    cw_pixel(x - 1, y, COL_STAR)
    cw_pixel(x + 1, y, COL_STAR)
    cw_pixel(x, y - 1, COL_STAR)
    cw_pixel(x, y + 1, COL_STAR)
    cw_pixel(x - 1, y - 1, COL_BALL_HI)

    i = i + 1
  end
end

# 5x7 7-segment radar LCD digits (green phosphor + dark ghost segments).
def draw_hub(now)
  # Compact central readout housing masks the sweep origin and crossing balls.
  cw_fill_rect(16, 25, 33, 11, COL_HUB_FRAME)
  cw_fill_rect(17, 25, 31, 1, COL_HUB_HI)
  cw_fill_rect(17, 26, 31, 9, COL_LCD_BG)
  cw_pixel(16, 25, COL_OUTER)
  cw_pixel(48, 25, COL_OUTER)
  cw_pixel(16, 35, COL_OUTER)
  cw_pixel(48, 35, COL_OUTER)

  var ghost = cw_rgb(8, 38, 28)
  var hh = cw_hour()
  var mm = cw_minute()
  cw_digits("seg", 19, 27, hh, 2, COL_LCD_TEXT, ghost)
  cw_fill_rect(31, 28, 2, 2, ghost)
  cw_fill_rect(31, 31, 2, 2, ghost)
  if (now % 1000) < 500
    cw_fill_rect(31, 28, 2, 2, COL_LCD_TEXT)
    cw_fill_rect(31, 31, 2, 2, COL_LCD_TEXT)
  end
  cw_digits("seg", 34, 27, mm, 2, COL_LCD_TEXT, ghost)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 2000 || dt < 0
    dt = 33
  end
  last_ms = now
  anim_ms = anim_ms + dt

  sweep_ang = sweep_ang + SWEEP_SPEED * dt * 0.001
  if sweep_ang >= 256.0
    sweep_ang = sweep_ang - 256.0
  end

  draw_device()
  draw_sweep()
  draw_blips()
  draw_balls(dt)
  draw_glint()
  draw_hub(now)
end
