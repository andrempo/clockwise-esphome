# Pinball clockface in Berry.
#
# A lively little arcade pinball table: neon side rails and cabinet lights, a
# triangular cluster of pop bumpers that flash and spray sparks on contact,
# red/orange slingshots, auto-flipping flippers, a fast bouncing ball with a
# dotted trail, and a drain/relaunch cycle. The time is a discreet, tiny
# amber HH:MM readout in the backglass strip at the top (size-1 font, blinking
# colon), flanked by chasing scoreboard lamps so it reads as the machine's
# scoreboard rather than a clock panel. Playfield action stays above y=54.

import math
import string

# RGB565 palette
var C_BG = 0x0864          # outer cabinet / dark blue
var C_PLAY = 0x10A6        # playfield base
var C_PLAY_DOT = 0x190A    # faint playfield insert dots
var C_BACK_BG = 0x1844     # backglass background
var C_PURPLE_DIM = 0x30AC
var C_BACK_BORDER = 0x78F4
var C_RAIL = 0x2DFC
var C_RAIL_DIM = 0x0A2D
var C_RAIL_HI = 0xA7BF
var C_CYAN = 0x073F
var C_CYAN_DIM = 0x0331
var C_MAGENTA = 0xF8F5
var C_MAGENTA_DIM = 0x784A
var C_MAGENTA_DK = 0x3004
var C_AMBER = 0xFDE0
var C_AMBER_DIM = 0x7A80
var C_AMBER_DK = 0x30E0
var C_RED = 0xF8E3
var C_RED_DIM = 0x8041
var C_RED_DK = 0x3000
var C_ORANGE = 0xFB62
var C_ORANGE_DIM = 0x7960
var C_WHITE = 0xFFFF
var C_PALE = 0xE6F6
var C_GRAY = 0x6BD1
var C_GRAY_DIM = 0x31C9
var C_PURPLE = 0x89FB
var C_PIVOT = 0xFDE0
var C_FLIP = 0xDEFD
var C_FLIP_EDGE = 0x7C14
var C_TIME = 0xFF32
var C_COLON = 0xFE8A
var C_COLON_DIM = 0x7AC3
var C_TRAIL = [0x52EF, 0x29AA, 0x18E6, 0x1083]

# Backglass lamp colors
var LAMP_ON = [C_CYAN, C_MAGENTA, C_AMBER]
var LAMP_DIM = [C_CYAN_DIM, C_MAGENTA_DIM, C_AMBER_DIM]
var LANE_X = [11, 31, 51]
var LANE_ON = [C_CYAN, C_AMBER, C_MAGENTA]
var LANE_DIM = [C_CYAN_DIM, C_AMBER_DIM, C_MAGENTA_DIM]

# Geometry: backglass y=0..8, top rail y=9, playfield y=10..52, bottom rail y=53.
var PF_L = 4.0
var PF_R = 60.0
var PF_T = 10.0
var DRAIN_Y = 51.0
var BALL_R = 1.4
var GRAVITY = 26.0
var MAX_SPEED = 130.0
var MIN_SPEED = 56.0
var MAX_STEP = 0.008

# Pop bumpers [x, y]
var BP_X = [31.5, 18.0, 45.0]
var BP_Y = [19.5, 27.5, 27.5]
var BP_R = 4.0
var BP_COL = [C_CYAN, C_MAGENTA, C_AMBER]
var BP_DIM = [C_CYAN_DIM, C_MAGENTA_DIM, C_AMBER_DIM]
var bp_flash = [0.0, 0.0, 0.0]

# Slingshot hypotenuse segments: left A->C, right A->C.
var SL_L_AX = 5.0
var SL_L_AY = 33.0
var SL_L_CX = 16.0
var SL_L_CY = 45.0
var SL_R_AX = 58.0
var SL_R_AY = 33.0
var SL_R_CX = 47.0
var SL_R_CY = 45.0
var sling_flash = [0.0, 0.0]
var sling_rows_l = []
var sling_rows_r = []

# Flippers (pivots and angles; left mirrors right around x=31.5)
var FL_PIV_LX = 20.0
var FL_PIV_LY = 45.0
var FL_PIV_RX = 43.0
var FL_PIV_RY = 45.0
var FL_LEN = 9.5
var FL_REST = 0.4712
var FL_UP = -0.3491
var flip_l = 0.0
var flip_r = 0.0
var flip_l_timer = 0.0
var flip_r_timer = 0.0

# Ball / scene state
var bx = 31.5
var by = 13.0
var vx = 0.0
var vy = 0.0
var ball_state = 0          # 0 = waiting to launch, 2 = live
var ball_timer = 200
var trail_x = [-10, -10, -10, -10]
var trail_y = [-10, -10, -10, -10]
var trail_tick = 0
var particles = []
var dots = []
var last_ms = 0
var lamp_flash = 0.0
var score = 0


def add_sparks(px, py, col, count)
  var i = 0
  while i < count
    var ang = cw_random(628) / 100.0
    var sp = 14.0 + cw_random(30)
    var life = 0.18 + cw_random(16) / 100.0
    var c = col
    if cw_random(3) == 0
      c = C_WHITE
    end
    particles.push([
      px,
      py,
      math.cos(ang) * sp,
      math.sin(ang) * sp,
      life,
      life,
      c
    ])
    i = i + 1
  end
end

def reset_trail()
  trail_x = [-10, -10, -10, -10]
  trail_y = [-10, -10, -10, -10]
  trail_tick = 0
end

def launch_ball(delay)
  ball_state = 0
  ball_timer = delay
  vx = 0.0
  vy = 0.0
  bx = 31.5
  by = 13.0
  reset_trail()
end

def collide_bumpers()
  var i = 0
  while i < 3
    var dx = bx - BP_X[i]
    var dy = by - BP_Y[i]
    var rr = BP_R + BALL_R
    var d2 = dx * dx + dy * dy
    if d2 < rr * rr
      var d = math.sqrt(d2)
      if d < 0.001
        dx = 0.0
        dy = -1.0
        d = 1.0
      end
      var nx = dx / d
      var ny = dy / d
      bx = BP_X[i] + nx * rr
      by = BP_Y[i] + ny * rr
      var vn = vx * nx + vy * ny
      if vn < 0.0
        vx = vx - 1.9 * vn * nx
        vy = vy - 1.9 * vn * ny
        vx = vx + nx * 24.0
        vy = vy + ny * 24.0
        bp_flash[i] = 0.24
        lamp_flash = 0.22
        score = score + 1
        add_sparks(bx, by, BP_COL[i], 5)
      end
    end
    i = i + 1
  end
end

# Bounce the ball off a thick line segment. Returns 1 if a real hit happened.
def collide_seg(ax, ay, cx, cy, thick, boost)
  var abx = cx - ax
  var aby = cy - ay
  var len2 = abx * abx + aby * aby
  var t = ((bx - ax) * abx + (by - ay) * aby) / len2
  if t < 0.0
    t = 0.0
  elif t > 1.0
    t = 1.0
  end
  var qx = ax + abx * t
  var qy = ay + aby * t
  var dx = bx - qx
  var dy = by - qy
  var d2 = dx * dx + dy * dy
  var rr = BALL_R + thick
  if d2 >= rr * rr
    return 0
  end
  var d = math.sqrt(d2)
  if d < 0.001
    dx = aby
    dy = -abx
    d = math.sqrt(dx * dx + dy * dy)
    if dy > 0.0
      dx = -dx
      dy = -dy
    end
  end
  var nx = dx / d
  var ny = dy / d
  bx = qx + nx * rr
  by = qy + ny * rr
  var vn = vx * nx + vy * ny
  if vn < 0.0
    vx = vx - 1.85 * vn * nx
    vy = vy - 1.85 * vn * ny
    vx = vx + nx * boost
    vy = vy + ny * boost
    return 1
  end
  return 0
end

def step_physics(st)
  vy = vy + GRAVITY * st
  bx = bx + vx * st
  by = by + vy * st

  var minx = PF_L + BALL_R
  var maxx = PF_R - BALL_R
  var miny = PF_T + BALL_R
  if bx < minx
    bx = minx
    vx = -vx
  elif bx > maxx
    bx = maxx
    vx = -vx
  end
  if by < miny
    by = miny
    vy = -vy
  end

  collide_bumpers()

  if collide_seg(SL_L_AX, SL_L_AY, SL_L_CX, SL_L_CY, 1.1, 28.0) == 1
    sling_flash[0] = 0.20
    lamp_flash = 0.18
    score = score + 1
    add_sparks(bx, by, C_ORANGE, 5)
  end
  if collide_seg(SL_R_AX, SL_R_AY, SL_R_CX, SL_R_CY, 1.1, 28.0) == 1
    sling_flash[1] = 0.20
    lamp_flash = 0.18
    score = score + 1
    add_sparks(bx, by, C_ORANGE, 5)
  end

  var la = FL_REST + (FL_UP - FL_REST) * flip_l
  var ltx = FL_PIV_LX + math.cos(la) * FL_LEN
  var lty = FL_PIV_LY + math.sin(la) * FL_LEN
  var ra = FL_REST + (FL_UP - FL_REST) * flip_r
  var rtx = FL_PIV_RX - math.cos(ra) * FL_LEN
  var rty = FL_PIV_RY + math.sin(ra) * FL_LEN

  var boost_l = 22.0
  if flip_l_timer > 0.0
    boost_l = 34.0
  end
  if collide_seg(FL_PIV_LX, FL_PIV_LY, ltx, lty, 1.4, boost_l) == 1
    lamp_flash = 0.14
    add_sparks(bx, by, C_FLIP, 3)
  end
  var boost_r = 22.0
  if flip_r_timer > 0.0
    boost_r = 34.0
  end
  if collide_seg(FL_PIV_RX, FL_PIV_RY, rtx, rty, 1.4, boost_r) == 1
    lamp_flash = 0.14
    add_sparks(bx, by, C_FLIP, 3)
  end

  var sp = math.sqrt(vx * vx + vy * vy)
  if sp > MAX_SPEED
    var f = MAX_SPEED / sp
    vx = vx * f
    vy = vy * f
  elif sp < MIN_SPEED && sp > 0.001
    var f = MIN_SPEED / sp
    vx = vx * f
    vy = vy * f
  end

  if by > DRAIN_Y
    add_sparks(bx, 51.0, C_RED, 8)
    ball_state = 0
    ball_timer = 480
    vx = 0.0
    vy = 0.0
    reset_trail()
  end
end

# Compact 5x7 plasma 7-segment digits for the backglass scoreboard.
var PF_SEG_DIGITS = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]
var PF_SEG_RECTS = [
  [1, 0, 3, 1], [4, 1, 1, 2], [4, 4, 1, 2], [1, 6, 3, 1],
  [0, 4, 1, 2], [0, 1, 1, 2], [1, 3, 3, 1]
]

def draw_pf_digit(x, y, d, on_col, off_col)
  var mask = PF_SEG_DIGITS[d]
  var s = 0
  while s < 7
    var r = PF_SEG_RECTS[s]
    var col = off_col
    if (mask & (1 << s)) != 0
      col = on_col
    end
    cw_fill_rect(x + r[0], y + r[1], r[2], r[3], col)
    s = s + 1
  end
end

def draw_backglass(now)
  cw_fill_rect(0, 0, 64, 9, C_BACK_BG)
  cw_fill_rect(0, 0, 64, 1, C_PURPLE_DIM)
  cw_fill_rect(0, 8, 64, 1, C_BACK_BORDER)
  cw_fill_rect(0, 1, 1, 7, C_PURPLE_DIM)
  cw_fill_rect(63, 1, 1, 7, C_PURPLE_DIM)

  # Flanking scoreboard LEDs: top row chases, bottom row pulses on hits.
  var i = 0
  while i < 3
    var lx = 3 + i * 5
    var rx = 59 - i * 5
    var top_c = LAMP_DIM[i]
    if ((int(now / 130) + i + score) % 3) == 0 || lamp_flash > 0.0
      top_c = LAMP_ON[i]
    end
    cw_fill_rect(lx, 1, 2, 2, top_c)
    cw_fill_rect(rx, 1, 2, 2, top_c)

    var bot_c = C_GRAY_DIM
    if lamp_flash > 0.0
      bot_c = C_PALE
    elif ((int(now / 260) + i) % 4) == 0
      bot_c = C_AMBER_DIM
    end
    cw_fill_rect(lx, 5, 2, 2, bot_c)
    cw_fill_rect(rx, 5, 2, 2, bot_c)
    i = i + 1
  end

  # Plasma-style 7-segment backglass HH:MM with softly blinking colon.
  var off_seg = cw_rgb(58, 22, 16)
  var hh = cw_hour()
  var mm = cw_minute()
  draw_pf_digit(19, 1, int(hh / 10), C_TIME, off_seg)
  draw_pf_digit(25, 1, hh % 10, C_TIME, off_seg)
  var cc = off_seg
  if (cw_second() % 2) == 0
    cc = C_COLON
  end
  cw_fill_rect(31, 2, 2, 2, cc)
  cw_fill_rect(31, 5, 2, 2, cc)
  draw_pf_digit(34, 1, int(mm / 10), C_TIME, off_seg)
  draw_pf_digit(40, 1, mm % 10, C_TIME, off_seg)
end

def draw_lanes(now)
  var i = 0
  while i < 3
    var col = LANE_DIM[i]
    if ((int(now / 180) + i + score) % 3) == 0 || lamp_flash > 0.0
      col = LANE_ON[i]
    end
    var cx = LANE_X[i]
    cw_fill_rect(cx - 2, 11, 5, 1, col)
    cw_fill_rect(cx - 1, 12, 3, 1, col)
    cw_pixel(cx, 13, col)
    i = i + 1
  end
end

def draw_playfield(now)
  cw_fill_rect(4, 10, 56, 43, C_PLAY)

  # Subtle static insert dots for playfield depth.
  var d = 0
  while d < size(dots)
    var p = dots[d]
    cw_pixel(p[0], p[1], C_PLAY_DOT)
    d = d + 1
  end

  # Neon side rails, top/bottom rails and corner bolts.
  cw_fill_rect(2, 9, 1, 45, C_RAIL_DIM)
  cw_fill_rect(3, 9, 1, 45, C_RAIL)
  cw_fill_rect(60, 9, 1, 45, C_RAIL)
  cw_fill_rect(61, 9, 1, 45, C_RAIL_DIM)
  cw_fill_rect(2, 9, 60, 1, C_RAIL_DIM)
  cw_fill_rect(2, 53, 60, 1, C_RAIL_DIM)
  cw_pixel(3, 10, C_RAIL_HI)
  cw_pixel(60, 10, C_RAIL_HI)
  cw_pixel(3, 52, C_RAIL_HI)
  cw_pixel(60, 52, C_RAIL_HI)

  # Chasing cabinet LEDs along the outer edges.
  var y = 12
  var idx = 0
  while y <= 52
    var on = ((int(now / 160) + idx) % 4)
    if on == 0
      cw_pixel(0, y, C_CYAN)
      cw_pixel(63, y, C_CYAN)
    elif on == 1
      cw_pixel(0, y, C_ORANGE_DIM)
      cw_pixel(63, y, C_ORANGE_DIM)
    elif on == 2
      cw_pixel(0, y, C_AMBER_DIM)
      cw_pixel(63, y, C_AMBER_DIM)
    end
    y = y + 4
    idx = idx + 1
  end

  draw_lanes(now)
end

def draw_slingshots()
  var col_l = C_RED_DIM
  var col_r = C_RED_DIM
  var edge_l = C_ORANGE
  var edge_r = C_ORANGE
  if sling_flash[0] > 0.0
    col_l = C_ORANGE
    edge_l = C_WHITE
  end
  if sling_flash[1] > 0.0
    col_r = C_ORANGE
    edge_r = C_WHITE
  end
  var i = 0
  while i < size(sling_rows_l)
    var r = sling_rows_l[i]
    cw_fill_rect(r[1], r[0], r[2] - r[1] + 1, 1, col_l)
    var r2 = sling_rows_r[i]
    cw_fill_rect(r2[1], r2[0], r2[2] - r2[1] + 1, 1, col_r)
    i = i + 1
  end
  cw_line(SL_L_AX, SL_L_AY, SL_L_CX, SL_L_CY, edge_l)
  cw_line(SL_R_AX, SL_R_AY, SL_R_CX, SL_R_CY, edge_r)
  # Small bright accents on the slingshot bodies.
  cw_pixel(7, 42, C_AMBER)
  cw_pixel(56, 42, C_AMBER)
  cw_pixel(8, 44, C_RED)
  cw_pixel(55, 44, C_RED)
end

def draw_bumpers()
  var i = 0
  while i < 3
    var cx = int(BP_X[i] + 0.5)
    var cy = int(BP_Y[i] + 0.5)
    var base = BP_COL[i]
    var dim = BP_DIM[i]
    if bp_flash[i] > 0.0
      cw_circle(cx, cy, 5, base)
      cw_fill_circle(cx, cy, 4, C_WHITE)
      cw_fill_circle(cx, cy, 2, base)
      cw_pixel(cx, cy, C_WHITE)
    else
      cw_fill_circle(cx, cy, 4, dim)
      cw_circle(cx, cy, 4, base)
      cw_fill_circle(cx, cy, 2, base)
      cw_pixel(cx, cy, C_WHITE)
    end
    i = i + 1
  end
end

def draw_flippers()
  # Left flipper
  var la = FL_REST + (FL_UP - FL_REST) * flip_l
  var ltx = FL_PIV_LX + math.cos(la) * FL_LEN
  var lty = FL_PIV_LY + math.sin(la) * FL_LEN
  var dx = ltx - FL_PIV_LX
  var dy = lty - FL_PIV_LY
  var ll = math.sqrt(dx * dx + dy * dy)
  var lnx = -dy / ll
  var lny = dx / ll
  cw_line(FL_PIV_LX + lnx, FL_PIV_LY + lny, ltx + lnx, lty + lny, C_FLIP_EDGE)
  cw_line(FL_PIV_LX - lnx, FL_PIV_LY - lny, ltx - lnx, lty - lny, C_FLIP_EDGE)
  cw_line(FL_PIV_LX, FL_PIV_LY, ltx, lty, C_FLIP)
  cw_fill_circle(int(FL_PIV_LX + 0.5), int(FL_PIV_LY + 0.5), 2, C_PIVOT)
  cw_pixel(int(FL_PIV_LX), int(FL_PIV_LY), C_WHITE)

  # Right flipper
  var ra = FL_REST + (FL_UP - FL_REST) * flip_r
  var rtx = FL_PIV_RX - math.cos(ra) * FL_LEN
  var rty = FL_PIV_RY + math.sin(ra) * FL_LEN
  var rdx = rtx - FL_PIV_RX
  var rdy = rty - FL_PIV_RY
  var rl = math.sqrt(rdx * rdx + rdy * rdy)
  var rnx = -rdy / rl
  var rny = rdx / rl
  cw_line(FL_PIV_RX + rnx, FL_PIV_RY + rny, rtx + rnx, rty + rny, C_FLIP_EDGE)
  cw_line(FL_PIV_RX - rnx, FL_PIV_RY - rny, rtx - rnx, rty - rny, C_FLIP_EDGE)
  cw_line(FL_PIV_RX, FL_PIV_RY, rtx, rty, C_FLIP)
  cw_fill_circle(int(FL_PIV_RX + 0.5), int(FL_PIV_RY + 0.5), 2, C_PIVOT)
  cw_pixel(int(FL_PIV_RX), int(FL_PIV_RY), C_WHITE)
end

def draw_particles()
  var i = 0
  while i < size(particles)
    var p = particles[i]
    var f = p[4] / p[5]
    var col = p[6]
    if f < 0.30
      col = cw_scale_color(col, 0.35)
    elif f < 0.62
      col = cw_scale_color(col, 0.65)
    end
    cw_pixel(int(p[0]), int(p[1]), col)
    i = i + 1
  end
end

def draw_trail_and_ball()
  var i = 0
  while i < 4
    if trail_x[i] >= 0
      cw_pixel(trail_x[i], trail_y[i], C_TRAIL[i])
    end
    i = i + 1
  end
  if ball_state == 2
    var x0 = int(bx - 1.0)
    var y0 = int(by - 1.0)
    cw_fill_rect(x0, y0, 2, 2, C_WHITE)
  end
end

def setup()
  last_ms = cw_millis()
  particles = []
  score = 0
  lamp_flash = 0.0
  bp_flash = [0.0, 0.0, 0.0]
  sling_flash = [0.0, 0.0]
  flip_l = 0.0
  flip_r = 0.0
  flip_l_timer = 0.0
  flip_r_timer = 0.0

  # Precompute the slingshot triangles row by row.
  sling_rows_l = []
  sling_rows_r = []
  var y = 33
  while y <= 45
    var xr = 5 + int((y - 33) * 11.0 / 12.0)
    sling_rows_l.push([y, 5, xr])
    sling_rows_r.push([y, 63 - xr, 58])
    y = y + 1
  end

  # Precompute faint static insert dots on the playfield.
  dots = [
    [7, 14], [10, 16], [56, 14], [53, 16],
    [7, 25], [9, 29], [56, 25], [54, 29],
    [24, 34], [31, 36], [39, 34], [28, 39], [35, 39]
  ]

  launch_ball(200)
  cw_clear(C_BG)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt < 0 || dt > 250
    dt = 33
  end
  last_ms = now
  var dts = dt / 1000.0

  # Decay flashes and lamp pulses.
  var i = 0
  while i < 3
    bp_flash[i] = bp_flash[i] - dts
    if bp_flash[i] < 0.0
      bp_flash[i] = 0.0
    end
    i = i + 1
  end
  i = 0
  while i < 2
    sling_flash[i] = sling_flash[i] - dts
    if sling_flash[i] < 0.0
      sling_flash[i] = 0.0
    end
    i = i + 1
  end
  lamp_flash = lamp_flash - dts
  if lamp_flash < 0.0
    lamp_flash = 0.0
  end

  # Flipper timers and animation.
  if flip_l_timer > 0.0
    flip_l_timer = flip_l_timer - dts
  end
  if flip_r_timer > 0.0
    flip_r_timer = flip_r_timer - dts
  end
  if flip_l_timer > 0.0
    flip_l = flip_l + 16.0 * dts
    if flip_l > 1.0
      flip_l = 1.0
    end
  else
    flip_l = flip_l - 9.0 * dts
    if flip_l < 0.0
      flip_l = 0.0
    end
  end
  if flip_r_timer > 0.0
    flip_r = flip_r + 16.0 * dts
    if flip_r > 1.0
      flip_r = 1.0
    end
  else
    flip_r = flip_r - 9.0 * dts
    if flip_r < 0.0
      flip_r = 0.0
    end
  end

  # Spark particles.
  i = 0
  while i < size(particles)
    var p = particles[i]
    p[0] = p[0] + p[2] * dts
    p[1] = p[1] + p[3] * dts
    p[3] = p[3] + 55.0 * dts
    p[4] = p[4] - dts
    if p[4] <= 0.0
      particles.remove(i)
    else
      i = i + 1
    end
  end

  # Drain pause then launch a fresh ball into the top arch.
  if ball_state == 0
    ball_timer = ball_timer - dt
    if ball_timer <= 0
      var side = cw_random(2)
      by = 13.0
      if side == 0
        bx = 45.0 + cw_random(600) / 100.0
        vx = -(34.0 + cw_random(28))
      else
        bx = 13.0 + cw_random(600) / 100.0
        vx = 34.0 + cw_random(28)
      end
      vy = 34.0 + cw_random(22)
      ball_state = 2
      lamp_flash = 0.25
      add_sparks(bx, by, C_WHITE, 4)
    end
  end

  if ball_state == 2
    # Auto-flip when the ball drops into a flipper zone.
    if by > 38.5 && by < 51.0 && vy > -4.0
      if bx > 9.0 && bx < 33.0 && flip_l_timer <= 0.0
        flip_l_timer = 0.20
      end
      if bx > 30.0 && bx < 54.0 && flip_r_timer <= 0.0
        flip_r_timer = 0.20
      end
    end

    var rem = dts
    while rem > 0.0 && ball_state == 2
      var st = rem
      if st > MAX_STEP
        st = MAX_STEP
      end
      step_physics(st)
      rem = rem - st
    end

    if ball_state == 2
      trail_tick = trail_tick + 1
      if trail_tick >= 2
        trail_tick = 0
        trail_x[3] = trail_x[2]
        trail_y[3] = trail_y[2]
        trail_x[2] = trail_x[1]
        trail_y[2] = trail_y[1]
        trail_x[1] = trail_x[0]
        trail_y[1] = trail_y[0]
        trail_x[0] = int(bx)
        trail_y[0] = int(by)
      end
    end
  end

  cw_clear(C_BG)
  draw_backglass(now)
  draw_playfield(now)
  draw_slingshots()
  draw_bumpers()
  draw_flippers()
  draw_particles()
  draw_trail_and_ball()
end
