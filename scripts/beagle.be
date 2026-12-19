# Sleepy beagle sleeping on his doghouse under a starry night sky.
# Berry clockface for Clockwise: RLE pixel-art layers, twinkling stars,
# gentle breathing, drifting Zzz and an occasional shooting star.

import string

var SKY_BANDS = [
  35, 35, 67, 67, 68, 68, 2148, 2148,
  2149, 2149, 2149, 2181, 2182, 2182, 2182, 2214,
  2215, 2215, 2215, 4295, 4296, 4296, 4296, 4296,
  4329, 4329, 4329, 4329, 4362, 4362, 4362, 4362,
]
var CLOCK_COLOR = 0xBE7E

var GROUND_RLE = [
  5, 59, 1, 2, 0x22A6, 12, 59, 1, 2, 0x22A6, 56, 59, 1, 2, 0x22A6, 62, 59, 1, 2, 0x22A6, 1, 60, 1, 1, 0x11E5, 2, 60, 1, 1, 0x22A6,
  6, 60, 2, 1, 0x11E5, 8, 60, 1, 1, 0x22A6, 11, 60, 1, 1, 0x11E5, 51, 60, 1, 1, 0x22A6, 52, 60, 1, 1, 0x11E5, 55, 60, 1, 1, 0x11E5,
  59, 60, 1, 1, 0x22A6, 60, 60, 2, 1, 0x11E5, 0, 61, 64, 1, 0x11E5, 0, 62, 64, 2, 0x0943,
]
var MOON_RLE = [
  54, 6, 2, 1, 0xFF72, 55, 7, 2, 1, 0xFF72, 55, 8, 3, 1, 0xFF72, 54, 9, 4, 1, 0xFF72, 54, 10, 5, 1, 0xFF72, 53, 11, 6, 1, 0xFF72,
  52, 12, 7, 1, 0xFF72, 47, 13, 1, 1, 0xFF72, 50, 13, 2, 2, 0xD5EC, 52, 13, 6, 2, 0xFF72, 47, 14, 3, 1, 0xFF72, 48, 15, 3, 1, 0xFF72,
  51, 15, 1, 1, 0xD5EC, 52, 15, 5, 1, 0xFF72, 49, 16, 7, 1, 0xFF72, 51, 17, 3, 1, 0xFF72,
]
var DOGHOUSE_RLE = [
  14, 38, 2, 2, 0xE267, 16, 38, 35, 2, 0xB965, 13, 40, 2, 1, 0xE267, 15, 40, 37, 1, 0xB965, 12, 41, 2, 3, 0xE267, 14, 41, 39, 1, 0xB965,
  14, 42, 37, 1, 0x80C4, 51, 42, 2, 1, 0xB965, 14, 43, 39, 1, 0xB965, 11, 44, 1, 1, 0xE267, 12, 44, 42, 1, 0xB965, 10, 45, 1, 3, 0xE267,
  11, 45, 44, 1, 0xB965, 11, 46, 1, 1, 0xB965, 12, 46, 41, 1, 0x80C4, 53, 46, 2, 1, 0xB965, 11, 47, 44, 1, 0xB965, 9, 48, 47, 1, 0x80C4,
  8, 49, 49, 2, 0x80C4, 20, 51, 25, 1, 0x78A3, 20, 52, 23, 1, 0xC9E6, 43, 52, 2, 2, 0x78A3, 20, 53, 1, 6, 0xC9E6, 21, 53, 22, 1, 0xA905,
  21, 54, 24, 1, 0x78A3, 21, 55, 22, 2, 0xA905, 43, 55, 2, 2, 0x78A3, 21, 57, 24, 1, 0x78A3, 21, 58, 22, 1, 0xA905, 43, 58, 2, 2, 0x78A3,
  20, 59, 23, 1, 0xA905, 20, 60, 25, 1, 0x78A3,
]
var SNOOPY_RLE = [
  17, 13, 3, 1, 0x9539, 16, 14, 1, 1, 0x9539, 17, 14, 2, 1, 0x1083, 19, 14, 5, 1, 0xF79D, 15, 15, 1, 3, 0x9539, 16, 15, 3, 2, 0x1083,
  19, 15, 6, 1, 0xF79D, 19, 16, 7, 1, 0xF79D, 16, 17, 2, 1, 0x1083, 18, 17, 9, 1, 0xF79D, 16, 18, 1, 1, 0x9539, 17, 18, 11, 1, 0xF79D,
  16, 19, 13, 1, 0xF79D, 16, 20, 14, 5, 0xF79D, 47, 20, 3, 1, 0xF79D, 46, 21, 5, 1, 0xF79D, 45, 22, 6, 1, 0xF79D, 45, 23, 5, 6, 0xF79D,
  50, 23, 1, 12, 0xBE3A, 16, 25, 3, 1, 0xF79D, 19, 25, 3, 1, 0x1083, 22, 25, 8, 1, 0xF79D, 39, 25, 3, 1, 0xF79D, 16, 26, 14, 2, 0xF79D,
  38, 26, 5, 1, 0xF79D, 37, 27, 7, 1, 0xF79D, 16, 28, 13, 5, 0xF79D, 29, 28, 1, 6, 0xBE3A, 30, 28, 13, 1, 0xF79D, 43, 28, 1, 1, 0xBE3A,
  30, 29, 20, 6, 0xF79D, 16, 33, 5, 1, 0xF79D, 21, 33, 4, 1, 0x1083, 25, 33, 4, 1, 0xF79D, 16, 34, 4, 3, 0xF79D, 20, 34, 6, 9, 0x1083,
  26, 34, 4, 2, 0xBE3A, 30, 35, 21, 1, 0xF79D, 26, 36, 25, 1, 0xF79D, 17, 37, 3, 1, 0xBE3A, 26, 37, 19, 1, 0xBE3A, 45, 37, 1, 1, 0xF79D,
  46, 37, 2, 1, 0xBE3A, 48, 37, 3, 1, 0xF79D, 31, 38, 4, 3, 0xF79D, 35, 38, 1, 2, 0xBE3A, 32, 41, 3, 1, 0xBE3A, 20, 43, 5, 1, 0x1083,
  21, 44, 4, 1, 0x1083, 21, 45, 3, 1, 0x1083, 22, 46, 2, 1, 0x1083,
]
var SNOOPY_BREATH_RLE = [
  17, 13, 3, 1, 0x9539, 16, 14, 1, 1, 0x9539, 17, 14, 2, 1, 0x1083, 19, 14, 5, 1, 0xF79D, 15, 15, 1, 3, 0x9539, 16, 15, 3, 2, 0x1083,
  19, 15, 6, 1, 0xF79D, 19, 16, 7, 1, 0xF79D, 16, 17, 2, 1, 0x1083, 18, 17, 9, 1, 0xF79D, 16, 18, 1, 1, 0x9539, 17, 18, 11, 1, 0xF79D,
  16, 19, 13, 1, 0xF79D, 47, 19, 3, 1, 0xF79D, 16, 20, 14, 5, 0xF79D, 46, 20, 5, 1, 0xF79D, 45, 21, 6, 1, 0xF79D, 45, 22, 5, 6, 0xF79D,
  50, 22, 1, 13, 0xBE3A, 39, 24, 3, 1, 0xF79D, 16, 25, 3, 1, 0xF79D, 19, 25, 3, 1, 0x1083, 22, 25, 8, 1, 0xF79D, 38, 25, 5, 1, 0xF79D,
  16, 26, 14, 1, 0xF79D, 37, 26, 7, 1, 0xF79D, 16, 27, 27, 1, 0xF79D, 43, 27, 1, 1, 0xBE3A, 16, 28, 13, 5, 0xF79D, 29, 28, 1, 6, 0xBE3A,
  30, 28, 20, 7, 0xF79D, 16, 33, 5, 1, 0xF79D, 21, 33, 4, 1, 0x1083, 25, 33, 4, 1, 0xF79D, 16, 34, 4, 3, 0xF79D, 20, 34, 6, 9, 0x1083,
  26, 34, 4, 2, 0xBE3A, 30, 35, 21, 1, 0xF79D, 26, 36, 9, 1, 0xF79D, 35, 36, 1, 1, 0xBE3A, 36, 36, 15, 1, 0xF79D, 17, 37, 3, 1, 0xBE3A,
  26, 37, 19, 1, 0xBE3A, 45, 37, 1, 1, 0xF79D, 46, 37, 2, 1, 0xBE3A, 48, 37, 3, 1, 0xF79D, 31, 38, 4, 2, 0xF79D, 35, 38, 1, 1, 0xBE3A,
  32, 40, 3, 1, 0xBE3A, 20, 43, 5, 1, 0x1083, 21, 44, 4, 1, 0x1083, 21, 45, 3, 1, 0x1083, 22, 46, 2, 1, 0x1083,
]

var Z_SMALL = [
  0, 0, 3, 1, 2, 1, 1, 1, 1, 2, 1, 1,
  0, 3, 3, 1,
]
var Z_MID = [
  0, 0, 4, 1, 3, 1, 1, 1, 2, 2, 1, 1,
  1, 3, 1, 1, 0, 4, 4, 1,
]
var Z_BIG = [
  0, 0, 5, 1, 4, 1, 1, 1, 3, 2, 1, 1,
  2, 3, 1, 1, 1, 4, 1, 1, 0, 5, 5, 1,
]
var ZZZ_COLORS = [
  65498, 59127, 46553, 27604,
]

var STARS = [
  [2, 1, 2, 2100, 0],
  [11, 2, 9, 1900, 0],
  [20, 1, 14, 3300, 0],
  [29, 2, 3, 1900, 0],
  [37, 1, 5, 2400, 1],
  [45, 2, 11, 1900, 0],
  [59, 2, 6, 2100, 0],
  [36, 8, 4, 1600, 0],
  [2, 14, 12, 1600, 0],
  [8, 13, 7, 1900, 0],
  [5, 18, 1, 2700, 0],
  [35, 15, 10, 2700, 0],
  [42, 16, 2, 1600, 0],
  [61, 13, 3, 3800, 1],
  [34, 20, 8, 2700, 0],
  [40, 19, 15, 2700, 0],
  [3, 23, 5, 2400, 0],
  [9, 27, 13, 3300, 0],
  [2, 32, 1, 3800, 0],
  [8, 35, 4, 3800, 1],
  [59, 22, 11, 2700, 0],
  [56, 27, 7, 2700, 0],
  [62, 30, 9, 2100, 1],
  [57, 35, 14, 1900, 0],
  [2, 42, 10, 2700, 0],
  [6, 47, 3, 1900, 0],
  [3, 52, 6, 3300, 0],
  [7, 57, 12, 2700, 0],
  [1, 57, 8, 1900, 0],
  [60, 40, 5, 2100, 0],
  [57, 45, 13, 2400, 0],
  [62, 49, 2, 2400, 1],
  [58, 53, 7, 2700, 0],
  [61, 57, 11, 3300, 0],
]
var STAR_COLORS = [
  10701, 25525, 46621, 65534,
]
var METEOR_COLORS = [
  65534, 57151, 44542, 31898,
  21301, 12848, 8556, 6409,
]

var BREATH_MS = 1600
var ZZZ_SPAWN_MS = 1150
var ZZZ_LIFE = 3600
var METEOR_LIFE = 850
var METEOR_FIRST_MS = 3200

var breath_last = 0
var breathing = false
var next_zzz = 0
var zzz_start = [-1, -1, -1]
var zzz_slot = 0
var next_meteor = 0
var meteor_start = -1
var rng = 1

def rnd(maxv)
  rng = (rng * 1103515245 + 12345) & 0x7fffffff
  return (rng >> 8) % maxv
end


def draw_z(x, y, data, color)
  var i = 0
  var n = size(data)
  while i < n
    cw_fill_rect(x + data[i], y + data[i + 1], data[i + 2], data[i + 3], color)
    i = i + 4
  end
end

def setup()
  rng = (cw_millis() & 0x7fffffff) | 1
  breathing = false
  breath_last = cw_millis()
  next_zzz = cw_millis() + 200
  zzz_start = [-1, -1, -1]
  zzz_slot = 0
  meteor_start = -1
  next_meteor = cw_millis() + METEOR_FIRST_MS
  cw_clear(SKY_BANDS[0])
end

def draw_stars(now)
  var i = 0
  var n = size(STARS)
  while i < n
    var s = STARS[i]
    var period = s[3]
    var t = ((now + s[2] * 173) % period) * 8 / period
    var tri = t
    if tri > 3
      tri = 7 - tri
    end
    var c = STAR_COLORS[tri]
    if s[4] == 1
      var arm = c
      if tri > 0
        arm = STAR_COLORS[tri - 1]
      end
      cw_fill_rect(s[0] - 1, s[1], 3, 1, arm)
      cw_fill_rect(s[0], s[1] - 1, 1, 3, arm)
      cw_pixel(s[0], s[1], c)
    else
      cw_pixel(s[0], s[1], c)
    end
    i = i + 1
  end
end

def draw_zzz(now)
  if now >= next_zzz
    zzz_start[zzz_slot] = now
    zzz_slot = (zzz_slot + 1) % 3
    next_zzz = now + ZZZ_SPAWN_MS
  end
  var i = 0
  while i < 3
    var st = zzz_start[i]
    if st >= 0
      var age = now - st
      if age < 0 || age >= ZZZ_LIFE
        zzz_start[i] = -1
      else
        var p = age * 1000 / ZZZ_LIFE
        var x = 28 + (p * 13) / 1000
        var y = 14 - (p * 7) / 1000
        if p < 250
          draw_z(x, y, Z_SMALL, ZZZ_COLORS[0])
        elif p < 520
          draw_z(x - 1, y - 1, Z_MID, ZZZ_COLORS[1])
        elif p < 780
          draw_z(x - 2, y - 2, Z_BIG, ZZZ_COLORS[2])
        else
          draw_z(x - 2, y - 2, Z_BIG, ZZZ_COLORS[3])
        end
      end
    end
    i = i + 1
  end
end

def draw_meteor(now)
  if meteor_start < 0
    if now >= next_meteor
      meteor_start = now
    end
  else
    var age = now - meteor_start
    if age >= METEOR_LIFE
      meteor_start = -1
      next_meteor = now + 18000 + rnd(12000)
    else
      var q = age * 1000 / METEOR_LIFE
      var k = 0
      while k < size(METEOR_COLORS)
        var qq = q - k * 55
        if qq < 0
          break
        end
        var tx = 46 - (qq * 13) / 1000
        var ty = 1 + (qq * 10) / 1000
        cw_pixel(tx, ty, METEOR_COLORS[k])
        k = k + 1
      end
    end
  end
end

# Soft moonlight 5x7 digits for the cozy night-sky HUD.
var BG_DIGITS = [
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

def draw_bg_digit(x, y, d, col, shadow)
  var rows = BG_DIGITS[d]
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
  var sh = cw_rgb(8, 16, 44)
  draw_bg_digit(3, 4, int(hh / 10), CLOCK_COLOR, sh)
  draw_bg_digit(9, 4, hh % 10, CLOCK_COLOR, sh)
  var ccol = cw_rgb(52, 66, 108)
  if (cw_millis() % 1000) < 500
    ccol = CLOCK_COLOR
  end
  cw_fill_rect(15, 5, 2, 2, ccol)
  cw_fill_rect(15, 8, 2, 2, ccol)
  draw_bg_digit(18, 4, int(mm / 10), CLOCK_COLOR, sh)
  draw_bg_digit(24, 4, mm % 10, CLOCK_COLOR, sh)
end

def update()
  var now = cw_millis()

  var i = 0
  var y = 0
  while i < 32
    cw_fill_rect(0, y, 64, 2, SKY_BANDS[i])
    i = i + 1
    y = y + 2
  end

  cw_draw_rle(0, 0, GROUND_RLE)
  cw_draw_rle(0, 0, MOON_RLE)
  draw_stars(now)
  cw_draw_rle(0, 0, DOGHOUSE_RLE)

  if now - breath_last >= BREATH_MS || now < breath_last
    breathing = !breathing
    breath_last = now
  end
  if breathing
    cw_draw_rle(0, 0, SNOOPY_BREATH_RLE)
  else
    cw_draw_rle(0, 0, SNOOPY_RLE)
  end

  draw_zzz(now)
  draw_meteor(now)
  draw_clock()
end
