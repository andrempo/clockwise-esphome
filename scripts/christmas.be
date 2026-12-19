# Christmas clockface in Berry.
# A decorated Christmas tree fills the night scene while a small clock sits
# in the upper-left corner. Stars and tree lights twinkle and snow drifts down.

import string

# RGB565 palette.
var SKY = 0x0043
var GREEN_DARK = 0x0244
var GREEN_MID = 0x03E6
var GREEN_LIGHT = 0x35EA
var TRUNK = 0x6A03
var STAR = 0xFEE7
var STAR_CORE = 0xFFDB
var SNOW = 0xE79F
var SNOW_DIM = 0x8DBC
var MOON = 0xEF55
var WARM = 0xFF97

var RED = 0xF145
var GOLD = 0xFDE3
var BLUE = 0x34BF
var WARM_DIM = 0x8BCB
var RED_DIM = 0x6882
var GOLD_DIM = 0x7A81
var BLUE_DIM = 0x1210

var CX = 34

# Star field: [x, y, phase]. Drawn before the tree so branches occlude stars.
var STARS = [
  [5, 16, 0], [11, 25, 2], [3, 34, 1], [9, 43, 3], [4, 52, 0],
  [14, 13, 1], [60, 16, 2], [57, 26, 0], [61, 34, 3],
  [56, 44, 1], [60, 53, 2], [43, 5, 1], [48, 12, 0],
]

# Tree ornament positions: [x, y, palette index].
var ORNAMENTS = [
  [33, 14, 0], [37, 18, 1], [31, 20, 2],
  [30, 24, 1], [39, 26, 0], [26, 29, 2], [35, 31, 3],
  [42, 33, 1], [23, 35, 0],
  [28, 39, 2], [40, 40, 1], [21, 43, 0], [33, 45, 3],
  [45, 46, 2], [17, 49, 1], [27, 50, 0], [38, 51, 2], [49, 52, 1],
]

var ORN_BASE = [RED, GOLD, BLUE, WARM]
var ORN_DIM = [RED_DIM, GOLD_DIM, BLUE_DIM, WARM_DIM]

# Gentle sideways wiggle for snowflakes, indexed by row and phase.
var DRIFT = [0, 1, 1, 0, -1, -1, 0, 0]

var FLAKE_COUNT = 20

var flake_x = []
var flake_y = []
var flake_speed = []
var flake_phase = []
var flake_big = []

var last_ms = 0
var rng = 1

def rnd(maxv)
  rng = (rng * 1103515245 + 12345) & 0x7fffffff
  return (rng >> 8) % maxv
end

def init_flake(i)
  flake_x[i] = 2 + rnd(cw_width() - 4)
  flake_y[i] = rnd(cw_height())
  flake_speed[i] = 4 + rnd(11)
  flake_phase[i] = rnd(8)
  if rnd(4) == 0
    flake_big[i] = 1
  else
    flake_big[i] = 0
  end
end

def setup()
  rng = (cw_millis() & 0x7fffffff) | 1
  flake_x = []
  flake_y = []
  flake_speed = []
  flake_phase = []
  flake_big = []
  var i = 0
  while i < FLAKE_COUNT
    flake_x.push(0)
    flake_y.push(0)
    flake_speed.push(0)
    flake_phase.push(0)
    flake_big.push(0)
    i = i + 1
  end
  i = 0
  while i < FLAKE_COUNT
    init_flake(i)
    i = i + 1
  end
  last_ms = cw_millis()
  cw_clear(SKY)
end

def draw_stars(now)
  var i = 0
  while i < size(STARS)
    var st = STARS[i]
    var x = st[0]
    var y = st[1]
    var beat = (now / 450 + st[2]) % 4
    if beat == 0
      cw_pixel(x, y, SNOW_DIM)
    elif beat == 1
      cw_pixel(x, y, SNOW)
    elif beat == 2
      cw_pixel(x, y, SNOW)
      cw_pixel(x - 1, y, SNOW_DIM)
      cw_pixel(x + 1, y, SNOW_DIM)
      cw_pixel(x, y - 1, SNOW_DIM)
      cw_pixel(x, y + 1, SNOW_DIM)
    else
      cw_pixel(x, y, SNOW)
    end
    i = i + 1
  end
end

def draw_moon()
  cw_fill_circle(58, 5, 3, MOON)
  cw_fill_circle(60, 4, 3, SKY)
end

def draw_ground()
  cw_fill_rect(0, 57, cw_width(), 7, SNOW)
  cw_fill_rect(0, 57, cw_width(), 1, SNOW_DIM)
end

def draw_tier(y0, rows, hw0, hw1)
  var maxst = (rows - 1) / 2
  if maxst < 1
    maxst = 1
  end
  var r = 0
  while r < rows
    var t = r / 2
    var hw = hw0 + ((hw1 - hw0) * t) / maxst
    var y = y0 + r
    var col = GREEN_MID
    if ((r / 2) % 2) == 1
      col = GREEN_DARK
    end
    cw_fill_rect(CX - hw, y, hw * 2 + 1, 1, col)
    if (r % 2) == 0
      var hi_w = hw / 3
      if hi_w < 1
        hi_w = 1
      end
      cw_fill_rect(CX - hw + 1, y, hi_w, 1, GREEN_LIGHT)
    end
    r = r + 1
  end
end

def draw_tree()
  # Trunk first so the lowest boughs overlap it.
  cw_fill_rect(CX - 2, 51, 5, 8, TRUNK)
  # Bottom, middle and top tiers.
  draw_tier(35, 21, 9, 22)
  draw_tier(20, 19, 4, 16)
  draw_tier(9, 14, 1, 10)
end

def draw_star()
  cw_fill_rect(CX - 1, 2, 3, 7, STAR)
  cw_fill_rect(CX - 3, 4, 7, 3, STAR)
  cw_fill_rect(CX - 1, 4, 3, 3, STAR_CORE)
  if ((cw_millis() / 350) % 2) == 0
    cw_pixel(CX, 5, 0xFFFF)
  end
end

def draw_ornaments(now)
  var i = 0
  while i < size(ORNAMENTS)
    var o = ORNAMENTS[i]
    var pi = o[2]
    var beat = (now / 280 + i * 2) % 5
    var col = ORN_DIM[pi]
    if beat != 0
      col = ORN_BASE[pi]
    end
    cw_fill_rect(o[0], o[1], 2, 2, col)
    if beat >= 3
      cw_pixel(o[0], o[1], WARM)
    end
    i = i + 1
  end
end

def update_snow(dt)
  var w = cw_width()
  var h = cw_height()
  var i = 0
  while i < FLAKE_COUNT
    var y = flake_y[i] + flake_speed[i] * dt / 1000.0
    if y >= h
      init_flake(i)
      y = flake_y[i] - 2
      flake_y[i] = y
    end
    flake_y[i] = y
    var iy = int(y)
    if iy >= 0
      var idx = (iy / 3 + flake_phase[i]) % 8
      var x = flake_x[i] + DRIFT[idx]
      if flake_big[i] == 1
        cw_fill_rect(x, iy, 2, 2, SNOW)
      else
        cw_pixel(x, iy, SNOW)
      end
    end
    i = i + 1
  end
end

# Warm festive 5x7 bold digits for the holiday clock.
var XMAS_DIGITS = [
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

def draw_xmas_digit(x, y, d, col, shadow)
  var rows = XMAS_DIGITS[d]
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

def draw_clock()
  var hh = cw_hour()
  var mm = cw_minute()
  var sh = cw_rgb(98, 18, 22)
  draw_xmas_digit(3, 2, int(hh / 10), WARM, sh)
  draw_xmas_digit(9, 2, hh % 10, WARM, sh)
  var ccol = GOLD_DIM
  if (cw_millis() % 1000) < 500
    ccol = GOLD
  end
  cw_fill_rect(15, 3, 2, 2, ccol)
  cw_fill_rect(15, 6, 2, 2, ccol)
  draw_xmas_digit(18, 2, int(mm / 10), WARM, sh)
  draw_xmas_digit(24, 2, mm % 10, WARM, sh)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  cw_clear(SKY)
  draw_stars(now)
  draw_moon()
  draw_ground()
  draw_tree()
  draw_ornaments(now)
  draw_star()
  update_snow(dt)
  draw_clock()
end
