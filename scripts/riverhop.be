# River Hop clockface in Berry.
#
# Classic river-crossing playfield filling the 64x64 matrix: lily-pad home row at the
# top, a three-lane river with scrolled logs and diving turtle rafts, a grassy
# median with a tiny roadside clock sign (HH:MM, blinking colon), a three-lane
# road with alternating cars and trucks, and a start bank at the bottom.
# A pixel frog hops forward lane by lane, rides logs/turtles, gets squished by
# traffic when it strays into a vehicle, celebrates on a lily pad when home,
# then blinks and respawns. The time is deliberately small (1x text on the
# median sign, above the y=54 notification strip); the frog and traffic are the
# star.

import math
import string

# --- Palette (RGB565) -------------------------------------------------------
var C_HOME_BANK = 0x1365
var C_MEDIAN = 0x1BE6
var C_MEDIAN_DARK = 0x12C4
var C_START_BANK = 0x1345
var C_START_DARK = 0x0A64
var C_BAY_WATER = 0x094B
var C_LILY = 0x35EA
var C_LILY_LIGHT = 0x6F4D
var C_LILY_DARK = 0x1C67
var C_WATER = 0x098F
var C_WAVE = 0x44DD
var C_WAVE_DIM = 0x2337
var C_ASPHALT = 0x2105
var C_LANE_LINE = 0xF646
var C_ROAD_EDGE = 0x5ACD
var C_SIGN = 0x4963
var C_SIGN_EDGE = 0x9326
var C_SIGN_BOLT = 0xDDAD
var C_TIME = 0xFF97
var C_COLON = 0xFE47
var C_COLON_DIM = 0x7AC3
var C_FROG_D = 0x12C4
var C_FROG_G = 0x5F4A
var C_FROG_L = 0xCFF0
var C_WHITE = 0xFFFF
var C_BLACK = 0x0000
var C_GLASS = 0x1948
var C_HEADLIGHT = 0xFFF2
var C_RED = 0xEA06
var C_RED_L = 0xFCB0
var C_CYAN = 0x3E5D
var C_CYAN_L = 0xAF9F
var C_YELLOW = 0xFE46
var C_YELLOW_L = 0xFF92
var C_MAGENTA = 0xDAB9
var C_MAGENTA_L = 0xFD5E
var C_BLUE = 0x5C7E
var C_BLUE_L = 0xA65F
var C_ORANGE = 0xF405
var C_ORANGE_L = 0xFDEF
var C_TRUCK_CAB = 0xF544
var C_TRUCK_STRIPE = 0x33DB
var C_TRUCK2_CAB = 0x447E
var C_TRUCK2_STRIPE = 0xDA27
var C_TRAILER = 0xCE9B
var C_WOOD = 0x92C5
var C_WOOD_LIGHT = 0xC408
var C_WOOD_DARK = 0x59A3
var C_TURTLE = 0x3D68
var C_TURTLE_LIGHT = 0x7F0D
var C_TURTLE_DARK = 0x1B45
var C_TURTLE_HEAD = 0x566B
var C_SPARK = 0xFFAF
var C_FLOWER = 0xFBD7
var C_BUSH = 0x1CA7
var C_START_PAD = 0x426B
var C_START_PAD_LIGHT = 0x7C12

var PI = 3.14159265

# --- Frog sprite: 7x7 rect runs [dx, dy, w, h, color] facing up ------------
var FROG_RUNS = [
  [1, 0, 2, 1, C_FROG_D], [4, 0, 2, 1, C_FROG_D],
  [0, 1, 1, 1, C_FROG_D], [1, 1, 2, 1, C_WHITE],
  [3, 1, 1, 1, C_FROG_D], [4, 1, 2, 1, C_WHITE],
  [6, 1, 1, 1, C_FROG_D],
  [0, 2, 1, 1, C_FROG_D], [1, 2, 1, 1, C_FROG_G],
  [2, 2, 1, 1, C_BLACK], [3, 2, 1, 1, C_FROG_G],
  [4, 2, 1, 1, C_BLACK], [5, 2, 1, 1, C_FROG_G],
  [6, 2, 1, 1, C_FROG_D],
  [0, 3, 1, 1, C_FROG_D], [1, 3, 5, 1, C_FROG_G],
  [6, 3, 1, 1, C_FROG_D],
  [1, 4, 1, 1, C_FROG_D], [2, 4, 3, 1, C_FROG_L],
  [5, 4, 1, 1, C_FROG_D],
  [0, 5, 1, 1, C_FROG_D], [1, 5, 1, 1, C_FROG_G],
  [2, 5, 3, 1, C_FROG_L], [5, 5, 1, 1, C_FROG_G],
  [6, 5, 1, 1, C_FROG_D],
  [0, 6, 1, 1, C_FROG_D], [2, 6, 1, 1, C_FROG_D],
  [3, 6, 1, 1, C_FROG_L], [4, 6, 1, 1, C_FROG_D],
  [6, 6, 1, 1, C_FROG_D]
]

# Squished frog: flattened 7x3.
var FROG_FLAT_RUNS = [
  [0, 0, 1, 1, C_FROG_D], [1, 0, 1, 1, C_BLACK],
  [2, 0, 3, 1, C_FROG_G], [5, 0, 1, 1, C_BLACK],
  [6, 0, 1, 1, C_FROG_D],
  [0, 1, 1, 1, C_FROG_D], [1, 1, 5, 1, C_FROG_L],
  [6, 1, 1, 1, C_FROG_D],
  [0, 2, 1, 1, C_FROG_D], [2, 2, 1, 1, C_FROG_D],
  [4, 2, 1, 1, C_FROG_D], [6, 2, 1, 1, C_FROG_D]
]

# --- Static lane geometry ---------------------------------------------------
# Lane tops for the frog: 0=start, 1..3 road (bottom to top), 4=median,
# 5..7 river (near to far), 8=home row.
var LANE_Y = [53, 47, 41, 34, 27, 20, 13, 6, 0]
var HOME_CX = [5, 18, 31, 44, 57]

# Homerow bays x starts: 0, 13, 26, 39, 52 (width 11).
# Median sign covers x=29..62, so the frog crosses the median on the left
# grass at x=2.0, never covering the time.
var MEDIAN_FROG_X = 2.0

# --- Runtime state ----------------------------------------------------------
var elapsed = 0.0
var last_ms = 0

var plat_bases = []
var plat_width = []
var plat_speed = []
var plat_right = []
var turtle_phases = []

var road_bases = []
var road_speed = []
var road_right = []
var road_width = []
var road_vy = []
var car_colors = []
var waves = []

var F_HOP = 1
var F_DWELL = 2
var F_HOME = 3
var F_SQUISH = 4
var F_RESPAWN = 5

var HOP_T = 0.26
var DWELL_T = 0.34
var HOME_T = 1.0
var SQUISH_T = 0.75
var RESPAWN_T = 0.45

var f_state = F_DWELL
var f_timer = 0.0
var f_lane = 0
var f_x = 28.0
var f_y = 53.0
var f_from_x = 28.0
var f_from_y = 53.0
var f_to_x = 28.0
var f_to_y = 53.0
var f_next = 0
var f_bay = 2

def absf(v)
  if v < 0.0
    return -v
  end
  return v
end

def draw_runs(runs, x, y)
  var i = 0
  while i < size(runs)
    var r = runs[i]
    cw_fill_rect(x + r[0], y + r[1], r[2], r[3], r[4])
    i = i + 1
  end
end

def turtle_phase(phase, t)
  var u = (t + phase) % 6.0
  if u < 0.0
    u = u + 6.0
  end
  if u < 4.4
    return 0
  elif u < 4.8
    return 1
  end
  return 2
end

def plat_left(li, base, t)
  var off = int(t * plat_speed[li]) % 64
  if plat_right[li]
    return (base + off) % 64
  end
  return (base + 64 - off) % 64
end

def draw_log(x, y, w)
  cw_fill_rect(x, y + 1, w, 2, C_WOOD)
  cw_fill_rect(x + 1, y, w - 2, 1, C_WOOD_LIGHT)
  cw_fill_rect(x, y + 3, w, 1, C_WOOD_DARK)
  cw_fill_rect(x + int(w / 2), y + 1, 1, 2, C_WOOD_DARK)
end

def draw_log_wrap(x, y, w)
  draw_log(x, y, w)
  if x + w > 64
    draw_log(x - 64, y, w)
  end
end

def draw_turtle(x, y, st)
  if st == 0
    cw_fill_rect(x, y + 1, 6, 2, C_TURTLE)
    cw_fill_rect(x + 1, y, 4, 1, C_TURTLE_LIGHT)
    cw_fill_rect(x + 2, y + 2, 2, 1, C_TURTLE_DARK)
    cw_fill_rect(x, y + 1, 1, 1, C_TURTLE_HEAD)
  elif st == 1
    cw_fill_rect(x + 1, y + 2, 4, 1, C_TURTLE_DARK)
    cw_fill_rect(x, y + 3, 6, 1, C_WAVE_DIM)
  else
    cw_fill_rect(x + 1, y + 2, 2, 1, C_WAVE_DIM)
    cw_fill_rect(x + 4, y + 3, 1, 1, C_WAVE_DIM)
  end
end

def draw_raft(x, y, st)
  var j = 0
  while j < 3
    draw_turtle(x + j * 6, y, st)
    j = j + 1
  end
end

def draw_raft_wrap(x, y, st)
  draw_raft(x, y, st)
  if x + 18 > 64
    draw_raft(x - 64, y, st)
  end
end

def draw_car(x, y, main, light, rightward)
  cw_fill_rect(x + 2, y, 3, 1, light)
  cw_fill_rect(x, y + 1, 7, 2, main)
  cw_fill_rect(x + 2, y + 1, 3, 1, C_GLASS)
  cw_fill_rect(x + 1, y + 3, 1, 1, C_BLACK)
  cw_fill_rect(x + 5, y + 3, 1, 1, C_BLACK)
  if rightward
    cw_pixel(x + 6, y + 2, C_HEADLIGHT)
    cw_pixel(x, y + 2, C_RED)
  else
    cw_pixel(x, y + 2, C_HEADLIGHT)
    cw_pixel(x + 6, y + 2, C_RED)
  end
end

def draw_car_wrap(x, y, main, light, rightward)
  draw_car(x, y, main, light, rightward)
  if x + 7 > 64
    draw_car(x - 64, y, main, light, rightward)
  end
end

def draw_truck(x, y, cab, stripe)
  cw_fill_rect(x + 4, y, 6, 3, C_TRAILER)
  cw_fill_rect(x + 4, y + 2, 6, 1, stripe)
  cw_fill_rect(x, y + 1, 4, 2, cab)
  cw_fill_rect(x + 1, y + 1, 2, 1, C_GLASS)
  cw_fill_rect(x + 1, y + 3, 2, 1, C_BLACK)
  cw_fill_rect(x + 5, y + 3, 2, 1, C_BLACK)
  cw_pixel(x, y + 2, C_HEADLIGHT)
  cw_pixel(x + 9, y + 1, C_RED)
end

def draw_truck_wrap(x, y, cab, stripe)
  draw_truck(x, y, cab, stripe)
  if x + 10 > 64
    draw_truck(x - 64, y, cab, stripe)
  end
end

# Wide arcade score digits (3x5 logical pixels drawn 2px wide x 1px tall).
var HOP_DIGITS = [
  [7, 5, 5, 5, 7],   # 0
  [2, 6, 2, 2, 7],   # 1
  [7, 1, 7, 4, 7],   # 2
  [7, 1, 7, 1, 7],   # 3
  [5, 5, 7, 1, 1],   # 4
  [7, 4, 7, 1, 7],   # 5
  [7, 4, 7, 5, 7],   # 6
  [7, 1, 1, 1, 1],   # 7
  [7, 5, 7, 5, 7],   # 8
  [7, 5, 7, 1, 7]    # 9
]

def draw_hop_digit(x, y, d, col)
  var rows = HOP_DIGITS[d]
  var r = 0
  while r < 5
    var bits = rows[r]
    var c = 0
    while c < 3
      if ((bits >> (2 - c)) & 1) != 0
        var s0 = c
        while c < 3 && ((bits >> (2 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + s0 * 2, y + r, (c - s0) * 2, 1, col)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def draw_time()
  # Roadside arcade scoreboard on the median, x=29..62, y=26..34.
  var inner = cw_rgb(8, 16, 22)
  cw_fill_rect(29, 26, 34, 9, C_SIGN_EDGE)
  cw_fill_rect(30, 27, 32, 7, inner)
  cw_pixel(30, 27, C_SIGN_BOLT)
  cw_pixel(61, 33, C_SIGN_BOLT)

  var hh = cw_hour()
  var mm = cw_minute()
  draw_hop_digit(31, 28, int(hh / 10), C_TIME)
  draw_hop_digit(38, 28, hh % 10, C_TIME)
  var colon_col = C_COLON
  if (cw_second() % 2) != 0
    colon_col = C_COLON_DIM
  end
  cw_fill_rect(45, 29, 2, 1, colon_col)
  cw_fill_rect(45, 31, 2, 1, colon_col)
  draw_hop_digit(48, 28, int(mm / 10), C_TIME)
  draw_hop_digit(55, 28, mm % 10, C_TIME)
end

def draw_scene()
  # --- Home row (y=0..6) ---
  cw_fill_rect(0, 0, 64, 7, C_HOME_BANK)
  cw_fill_rect(0, 6, 64, 1, C_MEDIAN_DARK)
  var i = 0
  while i < 5
    var bx = i * 13
    cw_fill_rect(bx, 1, 11, 5, C_BAY_WATER)
    cw_fill_rect(bx + 2, 2, 7, 1, C_LILY_LIGHT)
    cw_fill_rect(bx + 1, 3, 9, 1, C_LILY)
    cw_fill_rect(bx + 2, 4, 7, 1, C_LILY_DARK)
    if i == 0 || i == 4
      cw_pixel(bx + 4, 3, C_FLOWER)
      cw_pixel(bx + 6, 3, C_FLOWER)
    end
    i = i + 1
  end

  # --- River water (y=7..26) ---
  cw_fill_rect(0, 7, 64, 20, C_WATER)
  var shift = int(elapsed * 4.0) % 64
  i = 0
  while i < size(waves)
    var w = waves[i]
    var wx = (w[0] + shift) % 64
    cw_fill_rect(wx, w[1], 2, 1, C_WAVE)
    i = i + 1
  end

  # --- Median (y=27..33) ---
  cw_fill_rect(0, 27, 64, 7, C_MEDIAN)
  cw_fill_rect(0, 27, 29, 1, C_MEDIAN_DARK)
  cw_fill_rect(0, 33, 29, 1, C_MEDIAN_DARK)
  # Small clock icon and grass details on the left median.
  cw_circle(21, 30, 3, C_TIME)
  cw_pixel(21, 30, C_COLON)
  cw_pixel(22, 30, C_COLON)
  cw_pixel(21, 29, C_TIME)
  cw_pixel(13, 31, C_FLOWER)
  cw_pixel(14, 30, C_FLOWER)
  cw_pixel(15, 31, C_BUSH)

  # --- Road (y=34..52) ---
  cw_fill_rect(0, 34, 64, 19, C_ASPHALT)
  var x = 0
  while x < 64
    cw_fill_rect(x, 40, 4, 1, C_LANE_LINE)
    cw_fill_rect((x + 4) % 64, 46, 4, 1, C_LANE_LINE)
    x = x + 8
  end
  cw_fill_rect(0, 52, 64, 1, C_ROAD_EDGE)

  # --- Start bank (y=53..63) ---
  cw_fill_rect(0, 53, 64, 11, C_START_BANK)
  # Start pad under the frog.
  cw_fill_rect(25, 54, 13, 10, C_START_PAD)
  cw_fill_rect(26, 55, 11, 8, C_START_PAD_LIGHT)
  cw_fill_rect(28, 57, 2, 2, C_START_PAD)
  cw_fill_rect(32, 57, 2, 2, C_START_PAD)
  cw_fill_rect(30, 59, 2, 2, C_START_PAD)
  # Grass tufts and flowers on the banks.
  cw_fill_rect(6, 57, 3, 2, C_BUSH)
  cw_fill_rect(8, 56, 2, 2, C_BUSH)
  cw_pixel(6, 56, C_FLOWER)
  cw_fill_rect(14, 60, 2, 2, C_BUSH)
  cw_fill_rect(46, 58, 3, 2, C_BUSH)
  cw_fill_rect(50, 56, 2, 2, C_BUSH)
  cw_pixel(51, 56, C_FLOWER)
  cw_fill_rect(56, 60, 2, 2, C_BUSH)
  cw_fill_rect(3, 61, 2, 2, C_START_DARK)
  cw_fill_rect(40, 61, 2, 2, C_START_DARK)
  cw_fill_rect(20, 55, 2, 1, C_START_DARK)
  cw_fill_rect(43, 55, 2, 1, C_START_DARK)
end

def draw_river()
  var bases = plat_bases[2]
  var i = 0
  var x = 0
  while i < size(bases)
    x = plat_left(2, bases[i], elapsed)
    draw_log_wrap(x, 8, plat_width[2])
    i = i + 1
  end

  bases = plat_bases[1]
  i = 0
  while i < size(bases)
    x = plat_left(1, bases[i], elapsed)
    var st = turtle_phase(turtle_phases[i], elapsed)
    draw_raft_wrap(x, 15, st)
    i = i + 1
  end

  bases = plat_bases[0]
  i = 0
  while i < size(bases)
    x = plat_left(0, bases[i], elapsed)
    draw_log_wrap(x, 21, plat_width[0])
    i = i + 1
  end
end

def draw_road()
  var li = 0
  var i = 0
  var bases = []
  var off = 0
  var x = 0
  var col = []
  while li < 3
    bases = road_bases[li]
    off = int(elapsed * road_speed[li]) % 64
    i = 0
    while i < size(bases)
      if road_right[li]
        x = (bases[i] + off) % 64
      else
        x = (bases[i] + 64 - off) % 64
      end
      if li == 1
        if i == 0
          draw_truck_wrap(x, road_vy[li], C_TRUCK_CAB, C_TRUCK_STRIPE)
        else
          draw_truck_wrap(x, road_vy[li], C_TRUCK2_CAB, C_TRUCK2_STRIPE)
        end
      else
        var ci = (li * 2 + i) % 6
        col = car_colors[ci]
        draw_car_wrap(x, road_vy[li], col[0], col[1], road_right[li])
      end
      i = i + 1
    end
    li = li + 1
  end
end

def road_hit(lane, fx, fy, t)
  var li = lane - 1
  var bases = road_bases[li]
  var width = road_width[li]
  var y = road_vy[li]
  var off = int(t * road_speed[li]) % 64
  var ax = int(fx) + 1
  var ay = int(fy) + 2
  var i = 0
  while i < size(bases)
    var x = 0
    if road_right[li]
      x = (bases[i] + off) % 64
    else
      x = (bases[i] + 64 - off) % 64
    end
    if ax < x + width && ax + 5 > x && ay < y + 4 && ay + 4 > y
      return true
    end
    var x2 = x - 64
    if ax < x2 + width && ax + 5 > x2 && ay < y + 4 && ay + 4 > y
      return true
    end
    i = i + 1
  end
  return false
end

def river_snap(lane, cx, t)
  var li = lane - 5
  var bases = plat_bases[li]
  var width = plat_width[li]
  var half = width / 2.0
  var best_d = 999.0
  var best_c = 0.0
  var i = 0
  while i < size(bases)
    var x = plat_left(li, bases[i], t)
    var usable = true
    if lane == 6
      if turtle_phase(turtle_phases[i], t) != 0
        usable = false
      end
    end
    if usable
      if (cx >= x && cx <= x + width) || (cx >= x - 64 && cx <= x - 64 + width)
        return cx - 3.5
      end
      var c = x + half
      var d = absf(c - cx)
      var tx = c - 3.5
      if tx < -2.0 || tx > 59.0
        d = d + 50.0
      end
      if d < best_d
        best_d = d
        best_c = c
      end
      c = x - 64.0 + half
      d = absf(c - cx)
      tx = c - 3.5
      if tx < -2.0 || tx > 59.0
        d = d + 50.0
      end
      if d < best_d
        best_d = d
        best_c = c
      end
    end
    i = i + 1
  end
  return best_c - 3.5
end

def frog_place_start()
  f_lane = 0
  f_x = 28.0
  f_y = 53.0
  f_from_x = f_x
  f_from_y = f_y
  f_to_x = f_x
  f_to_y = f_y
end

def start_hop()
  var nl = f_lane + 1
  f_next = nl
  f_from_x = f_x
  f_from_y = f_y
  f_timer = 0.0
  if nl == 4
    f_to_x = MEDIAN_FROG_X
  elif nl == 8
    f_to_x = HOME_CX[f_bay] - 3.0
  elif nl == 5 || nl == 6 || nl == 7
    f_to_x = river_snap(nl, f_x + 3.5, elapsed + HOP_T)
  else
    f_to_x = f_x
  end
  f_to_y = LANE_Y[nl]
  f_state = F_HOP
end

def update_frog(dt)
  if f_state == F_DWELL
    f_timer = f_timer + dt
    if f_lane == 5 || f_lane == 6 || f_lane == 7
      var li = f_lane - 5
      if plat_right[li]
        f_x = f_x + plat_speed[li] * dt
      else
        f_x = f_x - plat_speed[li] * dt
      end
      if f_x < -7.0
        f_x = f_x + 64.0
      elif f_x > 64.0
        f_x = f_x - 64.0
      end
    end
    if f_lane >= 1 && f_lane <= 3
      if road_hit(f_lane, f_x, f_y, elapsed)
        f_state = F_SQUISH
        f_timer = 0.0
        return
      end
    end
    if f_timer >= DWELL_T
      start_hop()
    end
  elif f_state == F_HOP
    f_timer = f_timer + dt
    var p = f_timer / HOP_T
    if p > 1.0
      p = 1.0
    end
    var e = p * p * (3.0 - 2.0 * p)
    f_x = f_from_x + (f_to_x - f_from_x) * e
    f_y = f_from_y + (f_to_y - f_from_y) * p - 2.0 * math.sin(p * PI)
    if f_timer >= HOP_T
      f_lane = f_next
      f_x = f_to_x
      f_y = f_to_y
      f_timer = 0.0
      if f_lane == 8
        f_state = F_HOME
      else
        f_state = F_DWELL
      end
    end
  elif f_state == F_HOME
    f_timer = f_timer + dt
    if f_timer >= HOME_T
      f_bay = (f_bay + 1) % 5
      frog_place_start()
      f_state = F_RESPAWN
      f_timer = 0.0
    end
  elif f_state == F_SQUISH
    f_timer = f_timer + dt
    if f_timer >= SQUISH_T
      frog_place_start()
      f_state = F_RESPAWN
      f_timer = 0.0
    end
  elif f_state == F_RESPAWN
    f_timer = f_timer + dt
    if f_timer >= RESPAWN_T
      f_state = F_DWELL
      f_timer = 0.0
    end
  end
end

def draw_frog()
  if f_state == F_SQUISH
    draw_runs(FROG_FLAT_RUNS, int(f_x), int(f_y) + 2)
  elif f_state == F_RESPAWN
    if (int(f_timer * 15.0) % 2) == 0
      draw_runs(FROG_RUNS, int(f_x), int(f_y))
    end
  else
    draw_runs(FROG_RUNS, int(f_x), int(f_y))
    if f_state == F_HOME
      var fx = int(f_x)
      var fy = int(f_y)
      if (int(f_timer * 9.0) % 2) == 0
        cw_pixel(fx - 1, fy + 2, C_SPARK)
        cw_pixel(fx + 7, fy + 3, C_SPARK)
        cw_pixel(fx + 2, fy + 7, C_SPARK)
      else
        cw_pixel(fx + 7, fy + 1, C_SPARK)
        cw_pixel(fx - 1, fy + 4, C_SPARK)
        cw_pixel(fx + 5, fy + 7, C_SPARK)
      end
    end
  end
end

def setup()
  last_ms = cw_millis()
  elapsed = 0.0

  # River platforms: index 0=near lane (lane 5), 1=turtle lane (lane 6),
  # 2=far lane (lane 7).
  plat_bases = [[0, 32], [4, 38], [2, 34]]
  plat_width = [20, 18, 18]
  plat_speed = [16.0, 13.0, 19.0]
  plat_right = [true, false, false]
  turtle_phases = [0.0, 3.0]

  # Road lanes: index 0=bottom (lane 1), 1=middle trucks (lane 2),
  # 2=top (lane 3).
  road_bases = [[25, 57], [0, 32], [5, 37]]
  road_speed = [27.0, 18.0, 33.0]
  road_right = [true, false, true]
  road_width = [7, 10, 7]
  road_vy = [48, 42, 35]

  car_colors = []
  car_colors.push([C_RED, C_RED_L])
  car_colors.push([C_CYAN, C_CYAN_L])
  car_colors.push([C_YELLOW, C_YELLOW_L])
  car_colors.push([C_MAGENTA, C_MAGENTA_L])
  car_colors.push([C_BLUE, C_BLUE_L])
  car_colors.push([C_ORANGE, C_ORANGE_L])

  waves = []
  var i = 0
  while i < 16
    waves.push([(i * 17 + 3) % 64, 8 + (i * 5) % 18])
    i = i + 1
  end

  f_bay = 2
  f_state = F_DWELL
  f_timer = 0.0
  frog_place_start()
  cw_clear(C_ASPHALT)
end

def update()
  var now = cw_millis()
  var dtms = now - last_ms
  if dtms > 250 || dtms < 0
    dtms = 33
  end
  last_ms = now
  var dt = dtms / 1000.0
  elapsed = elapsed + dt

  draw_scene()
  draw_time()
  draw_river()
  draw_road()
  update_frog(dt)
  draw_frog()
end
