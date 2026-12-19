# Aquarium clockface in Berry.
#
# Calm pixel-art underwater scene: dark-to-teal water gradient, shimmering
# light shafts, sandy bottom with pebbles and a starfish, swaying seaweed,
# rising bubbles and a small cast of animated fish (clownfish, two blue fish,
# a puffer and a crab walking on the sand). A small wooden tank plaque in the
# top-left shows HH:MM in warm gold text, leaving the water open above the fish.

import math
import string

# Palette (RGB565)
var WATER_TOP = 0x0064       # rgb(4, 14, 36)
var WATER_BOT = 0x130C       # rgb(16, 96, 102)
var WOOD_DARK = 0x4122       # rgb(64, 38, 22)
var WOOD_MID = 0x7224        # rgb(112, 70, 38)
var WOOD_HI = 0xABA8         # rgb(170, 116, 64)
var PANEL = 0x00C3           # rgb(6, 24, 30)
var TEXT_COL = 0xFECD        # rgb(255, 218, 110)
var SAND_HI = 0xDE31         # rgb(222, 198, 140)
var SAND_MID = 0xBD2D        # rgb(190, 164, 110)
var SAND_DARK = 0x8BAA       # rgb(140, 118, 80)
var PEB_GRAY = 0x7C10        # rgb(120, 128, 132)
var PEB_LIGHT = 0xB594       # rgb(176, 176, 164)
var PEB_BROWN = 0x72A7       # rgb(112, 84, 60)
var PEB_DARK = 0x49E7        # rgb(72, 62, 56)
var PLANT_DARK = 0x0B09      # rgb(12, 96, 72)
var PLANT_MID = 0x1C2A       # rgb(28, 132, 86)
var PLANT_HI = 0x55EE        # rgb(84, 188, 116)
var BUBBLE = 0x869C          # rgb(128, 210, 224)
var BUBBLE_HI = 0xDFDF       # rgb(220, 248, 248)
var RAY_TINT = 0xBFBD        # rgb(188, 244, 238)

# Sprite rectangle runs: x, y, w, h, color (repeated). Widths:
# clown 16x9, blue 11x6, puffer 13x11, crab 13x8.
var CLOWN_A_RLE = [
  5, 0, 1, 2, 0x1062, 6, 0, 4, 1, 0xC222, 10, 0, 1, 1, 0x1062, 4, 1, 1, 1, 0x1062,
  6, 1, 1, 1, 0xFD28, 7, 1, 3, 1, 0xF343, 10, 1, 1, 1, 0xFD28, 11, 1, 2, 1, 0x1062,
  2, 2, 1, 5, 0x1062, 3, 2, 2, 5, 0xF343, 5, 2, 2, 5, 0xFFDE, 7, 2, 2, 6, 0xF343,
  9, 2, 2, 5, 0xFFDE, 11, 2, 2, 1, 0xF343, 13, 2, 1, 5, 0x1062, 0, 3, 1, 3, 0x1062,
  1, 3, 1, 3, 0xC222, 11, 3, 1, 4, 0xF343, 12, 3, 1, 2, 0xFFDE, 14, 3, 1, 2, 0xF343,
  15, 3, 1, 2, 0x1062, 12, 5, 1, 2, 0xF343, 4, 7, 2, 1, 0x1062, 6, 7, 1, 1, 0xFD28,
  9, 7, 1, 1, 0xF343, 10, 7, 1, 1, 0xFD28, 11, 7, 2, 1, 0x1062, 5, 8, 6, 1, 0x1062
]
var CLOWN_B_RLE = [
  5, 0, 1, 2, 0x1062, 6, 0, 4, 1, 0xC222, 10, 0, 1, 1, 0x1062, 4, 1, 1, 1, 0x1062,
  6, 1, 1, 1, 0xFD28, 7, 1, 3, 1, 0xF343, 10, 1, 1, 1, 0xFD28, 11, 1, 2, 1, 0x1062,
  2, 2, 1, 5, 0x1062, 3, 2, 2, 5, 0xF343, 5, 2, 2, 5, 0xFFDE, 7, 2, 2, 6, 0xF343,
  9, 2, 2, 5, 0xFFDE, 11, 2, 2, 1, 0xF343, 13, 2, 1, 5, 0x1062, 11, 3, 1, 4, 0xF343,
  12, 3, 1, 2, 0xFFDE, 14, 3, 1, 2, 0xF343, 15, 3, 1, 2, 0x1062, 0, 4, 1, 3, 0x1062,
  1, 4, 1, 3, 0xC222, 12, 5, 1, 2, 0xF343, 4, 7, 2, 1, 0x1062, 6, 7, 1, 1, 0xFD28,
  9, 7, 1, 1, 0xF343, 10, 7, 1, 1, 0xFD28, 11, 7, 2, 1, 0x1062, 5, 8, 6, 1, 0x1062
]
var BLUE_A_RLE = [
  4, 0, 4, 1, 0x1062, 2, 1, 2, 1, 0x1062, 4, 1, 4, 1, 0x75FF, 8, 1, 2, 1, 0x1062,
  0, 2, 1, 2, 0x1062, 1, 2, 1, 2, 0x239C, 2, 2, 1, 2, 0x75FF, 3, 2, 4, 2, 0x239C,
  7, 2, 1, 1, 0xFFDE, 8, 2, 1, 1, 0x1062, 9, 2, 1, 2, 0x75FF, 10, 2, 1, 2, 0x1062,
  7, 3, 2, 1, 0x75FF, 1, 4, 2, 1, 0x1062, 3, 4, 1, 1, 0x75FF, 4, 4, 4, 1, 0x239C,
  8, 4, 2, 1, 0x1062, 3, 5, 5, 1, 0x1062
]
var BLUE_B_RLE = [
  4, 0, 4, 1, 0x1062, 0, 1, 1, 1, 0x1062, 1, 1, 1, 1, 0x239C, 2, 1, 2, 1, 0x1062,
  4, 1, 4, 1, 0x75FF, 8, 1, 2, 1, 0x1062, 2, 2, 1, 2, 0x75FF, 3, 2, 4, 2, 0x239C,
  7, 2, 1, 1, 0xFFDE, 8, 2, 1, 1, 0x1062, 9, 2, 1, 2, 0x75FF, 10, 2, 1, 2, 0x1062,
  7, 3, 2, 1, 0x75FF, 1, 4, 2, 1, 0x1062, 3, 4, 1, 1, 0x75FF, 4, 4, 4, 1, 0x239C,
  8, 4, 2, 1, 0x1062, 3, 5, 5, 1, 0x1062
]
var PUFFER_A_RLE = [
  2, 0, 1, 3, 0x1062, 6, 0, 2, 2, 0x1062, 11, 0, 1, 1, 0x1062, 3, 1, 3, 1, 0x1062,
  8, 1, 3, 1, 0x1062, 1, 2, 1, 1, 0x1062, 3, 2, 7, 1, 0xF689, 10, 2, 2, 1, 0x1062,
  0, 3, 1, 4, 0x1062, 1, 3, 6, 2, 0xF689, 7, 3, 2, 1, 0xFFDE, 9, 3, 1, 1, 0x1062,
  10, 3, 2, 2, 0xF689, 12, 3, 1, 4, 0x1062, 7, 4, 1, 1, 0xFFDE, 8, 4, 1, 1, 0x1062,
  9, 4, 1, 4, 0xF689, 1, 5, 1, 2, 0xBCA5, 2, 5, 1, 2, 0xFF74, 3, 5, 6, 3, 0xF689,
  10, 5, 1, 4, 0x1062, 11, 5, 1, 2, 0xFF74, 1, 7, 2, 1, 0x1062, 11, 7, 1, 1, 0x1062,
  2, 8, 8, 1, 0x1062, 2, 9, 1, 1, 0x1062, 6, 9, 2, 1, 0x1062, 11, 9, 1, 1, 0x1062
]
var PUFFER_B_RLE = [
  2, 1, 1, 3, 0x1062, 6, 1, 2, 2, 0x1062, 11, 1, 1, 1, 0x1062, 3, 2, 3, 1, 0x1062,
  8, 2, 3, 1, 0x1062, 1, 3, 1, 1, 0x1062, 3, 3, 7, 1, 0xF689, 10, 3, 2, 1, 0x1062,
  0, 4, 1, 4, 0x1062, 1, 4, 6, 2, 0xF689, 7, 4, 2, 1, 0xFFDE, 9, 4, 1, 1, 0x1062,
  10, 4, 2, 2, 0xF689, 12, 4, 1, 4, 0x1062, 7, 5, 1, 1, 0xFFDE, 8, 5, 1, 1, 0x1062,
  9, 5, 1, 4, 0xF689, 1, 6, 1, 2, 0xBCA5, 2, 6, 1, 2, 0xFF74, 3, 6, 6, 3, 0xF689,
  10, 6, 1, 4, 0x1062, 11, 6, 1, 2, 0xFF74, 1, 8, 2, 1, 0x1062, 11, 8, 1, 1, 0x1062,
  2, 9, 8, 1, 0x1062, 2, 10, 1, 1, 0x1062, 6, 10, 2, 1, 0x1062, 11, 10, 1, 1, 0x1062
]
var CRAB_A_RLE = [
  2, 0, 1, 2, 0x1062, 5, 0, 1, 3, 0x1062, 9, 0, 1, 3, 0x1062, 12, 0, 1, 2, 0x1062,
  1, 1, 1, 2, 0xD9A4, 3, 1, 1, 7, 0xD9A4, 11, 1, 1, 4, 0xD9A4, 0, 2, 1, 2, 0xD9A4,
  2, 2, 1, 4, 0xD9A4, 4, 2, 1, 1, 0x1062, 6, 2, 3, 1, 0x1062, 10, 2, 1, 4, 0xD9A4,
  12, 2, 1, 2, 0xD9A4, 1, 3, 1, 1, 0x90E2, 4, 3, 6, 1, 0xD9A4, 1, 4, 1, 1, 0xD9A4,
  4, 4, 1, 1, 0xFFDE, 5, 4, 1, 1, 0x1062, 6, 4, 1, 4, 0xD9A4, 7, 4, 1, 1, 0x1062,
  8, 4, 1, 1, 0xFFDE, 9, 4, 1, 4, 0xD9A4, 4, 5, 2, 1, 0xD9A4, 7, 5, 2, 1, 0xD9A4,
  1, 6, 1, 1, 0xD9A4, 5, 6, 1, 2, 0xD9A4, 7, 6, 1, 2, 0xD9A4, 11, 6, 1, 1, 0xD9A4,
  0, 7, 1, 1, 0xD9A4, 12, 7, 1, 1, 0xD9A4
]
var CRAB_B_RLE = [
  2, 0, 1, 2, 0x1062, 5, 0, 1, 3, 0x1062, 9, 0, 1, 3, 0x1062, 12, 0, 1, 2, 0x1062,
  1, 1, 1, 2, 0xD9A4, 3, 1, 1, 5, 0xD9A4, 11, 1, 1, 4, 0xD9A4, 0, 2, 1, 2, 0xD9A4,
  2, 2, 1, 5, 0xD9A4, 4, 2, 1, 1, 0x1062, 6, 2, 3, 1, 0x1062, 10, 2, 1, 5, 0xD9A4,
  12, 2, 1, 2, 0xD9A4, 1, 3, 1, 1, 0x90E2, 4, 3, 6, 1, 0xD9A4, 1, 4, 1, 1, 0xD9A4,
  4, 4, 1, 1, 0xFFDE, 5, 4, 1, 1, 0x1062, 6, 4, 1, 4, 0xD9A4, 7, 4, 1, 1, 0x1062,
  8, 4, 1, 1, 0xFFDE, 9, 4, 1, 2, 0xD9A4, 4, 5, 2, 1, 0xD9A4, 7, 5, 2, 2, 0xD9A4,
  4, 6, 1, 1, 0xD9A4, 3, 7, 1, 1, 0xD9A4, 5, 7, 1, 1, 0xD9A4, 7, 7, 1, 1, 0xD9A4,
  9, 7, 1, 1, 0xD9A4
]

# Starfish on the sand (5x5 coral star)
var STAR_RLE = [
  2, 0, 1, 1, 0xEB88, 1, 1, 1, 1, 0xEB88, 2, 1, 1, 1, 0xFDB0, 3, 1, 1, 1, 0xEB88,
  0, 2, 1, 1, 0xEB88, 1, 2, 3, 1, 0xFDB0, 4, 2, 1, 1, 0xEB88, 1, 3, 1, 1, 0xEB88,
  2, 3, 1, 1, 0xFDB0, 3, 3, 1, 1, 0xEB88, 1, 4, 1, 1, 0xEB88, 3, 4, 1, 1, 0xEB88
]

# Pebbles resting on the sand (x, y, w, h, color runs)
var PEBBLE_RLE = [
  12, 55, 4, 2, PEB_GRAY, 13, 55, 2, 1, PEB_LIGHT,
  29, 58, 5, 2, PEB_BROWN, 30, 58, 3, 1, PEB_LIGHT,
  45, 53, 3, 2, PEB_LIGHT, 46, 53, 1, 1, PEB_GRAY,
  54, 60, 4, 2, PEB_GRAY, 55, 60, 2, 1, PEB_LIGHT,
  17, 61, 3, 2, PEB_DARK, 18, 61, 1, 1, PEB_BROWN,
  38, 60, 3, 1, PEB_BROWN, 47, 56, 2, 1, PEB_DARK
]

# Fish boundaries / speeds
var CLOWN_W = 16
var CLOWN_H = 9
var BLUE_W = 11
var BLUE_H = 6
var PUFFER_W = 13
var PUFFER_H = 11
var CRAB_W = 13
var CRAB_H = 8
var CLOWN_SPEED = 9.0
var BLUE1_SPEED = 14.0
var BLUE2_SPEED = 11.0
var PUFFER_SPEED = 5.5
var CRAB_SPEED = 3.5
var CRAB_MIN_X = 9.0
var CRAB_MAX_X = 42.0

# Runtime state
var last_ms = 0
var water_rows = []
var ray_cols = []
var ray_runs = []
var sand_y = []
var sand_runs = []
var plants = []
var bubbles = []

var clown_x = 2.0
var clown_dir = 1
var blue1_x = 48.0
var blue1_dir = -1
var blue2_x = 12.0
var blue2_dir = 1
var puffer_x = 36.0
var puffer_dir = -1
var crab_x = 18.0
var crab_dir = 1



def draw_rle_opt(x, y, data, w, flip)
  if !flip
    cw_draw_rle(x, y, data)
    return
  end
  var i = 0
  var n = size(data)
  while i < n
    cw_fill_rect(x + w - data[i] - data[i + 2], y + data[i + 1], data[i + 2], data[i + 3], data[i + 4])
    i = i + 5
  end
end

def setup()
  last_ms = cw_millis()

  # Water gradient rows
  water_rows = []
  var y = 0
  while y < 64
    var t = y / 51.0
    if t > 1.0
      t = 1.0
    end
    water_rows.push(cw_lerp_color(WATER_TOP, WATER_BOT, t))
    y = y + 1
  end

  # Ray color per row (subtle tint of water) and dithered shaft pixels
  ray_cols = []
  y = 0
  while y < 64
    ray_cols.push(cw_lerp_color(water_rows[y], RAY_TINT, 0.30))
    y = y + 1
  end
  ray_runs = []
  var bases = [2, 24, 46]
  var s = 0
  while s < 3
    y = 12
    while y <= 51
      var rx = bases[s] + int((y - 12) * 0.35)
      var rw = 2
      if y % 4 == 0
        rw = 3
      end
      ray_runs.push([rx, y, rw, ray_cols[y]])
      y = y + 1
    end
    s = s + 1
  end

  # Wavy sand surface height per x
  sand_y = []
  var x = 0
  while x < 64
    var sy = 51 + int(1.6 * math.sin(x * 0.19 + 0.5))
    sand_y.push(sy)
    x = x + 1
  end

  # Horizontal sand runs per row (fewer draws than per-column fill)
  sand_runs = []
  y = 49
  while y < 64
    x = 0
    while x < 64
      if sand_y[x] <= y
        var x0 = x
        while x < 64 && sand_y[x] <= y
          x = x + 1
        end
        var col = SAND_MID
        if y <= 50
          col = SAND_HI
        elif y >= 57
          col = SAND_DARK
        end
        sand_runs.push([x0, y, x - x0, col])
      else
        x = x + 1
      end
    end
    y = y + 1
  end

  # Seaweed plants: x, base_y, segments, phase, stem color, tip color
  plants = [
    [4, sand_y[5] + 1, 10, 0.0, PLANT_DARK, PLANT_MID],
    [9, sand_y[10] + 1, 7, 1.7, PLANT_MID, PLANT_HI],
    [50, sand_y[51] + 1, 7, 2.9, PLANT_MID, PLANT_HI],
    [57, sand_y[58] + 1, 11, 4.1, PLANT_DARK, PLANT_MID]
  ]

  # Bubbles: x, y (real), speed px/s, big flag, phase
  bubbles = [
    [7.0, 46.0, 7.0, 1, 0.0],
    [10.0, 34.0, 8.0, 0, 1.4],
    [52.0, 47.0, 7.5, 1, 2.1],
    [55.0, 31.0, 9.0, 0, 3.3],
    [30.0, 48.0, 6.0, 0, 4.2],
    [33.0, 27.0, 8.5, 0, 5.0]
  ]

  clown_x = 2.0
  clown_dir = 1
  blue1_x = 48.0
  blue1_dir = -1
  blue2_x = 12.0
  blue2_dir = 1
  puffer_x = 36.0
  puffer_dir = -1
  crab_x = 18.0
  crab_dir = 1

  cw_clear(WATER_TOP)
end

def draw_water()
  var y = 0
  while y < 52
    cw_fill_rect(0, y, 64, 1, water_rows[y])
    y = y + 1
  end
end

def draw_rays(now)
  var tick = int(now / 160)
  var i = 0
  var n = size(ray_runs)
  while i < n
    var r = ray_runs[i]
    if (tick + i) % 23 != 0
      cw_fill_rect(r[0], r[1], r[2], 1, r[3])
    end
    i = i + 1
  end
end

def draw_sign()
  # Small wooden label plaque tucked in the top-left corner (35x11 px).
  cw_fill_rect(1, 1, 35, 11, WOOD_DARK)
  cw_fill_rect(2, 2, 33, 9, WOOD_MID)
  cw_fill_rect(2, 2, 33, 1, WOOD_HI)
  cw_fill_rect(3, 3, 31, 7, PANEL)
  # Corner studs
  cw_pixel(2, 10, WOOD_HI)
  cw_pixel(34, 2, WOOD_HI)
end

# Bold 5x7 aquarium-sign digits (warm amber on the dark teal plaque).
var AQ_DIGITS = [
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

def draw_aq_digit(x, y, d, col)
  var rows = AQ_DIGITS[d]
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

def draw_clock()
  var hh = cw_hour()
  var mm = cw_minute()
  draw_aq_digit(5, 3, int(hh / 10), TEXT_COL)
  draw_aq_digit(11, 3, hh % 10, TEXT_COL)
  var ccol = cw_rgb(112, 88, 42)
  if (cw_millis() % 1000) < 500
    ccol = TEXT_COL
  end
  cw_fill_rect(17, 4, 2, 2, ccol)
  cw_fill_rect(17, 7, 2, 2, ccol)
  draw_aq_digit(20, 3, int(mm / 10), TEXT_COL)
  draw_aq_digit(26, 3, mm % 10, TEXT_COL)
end

def draw_fishes(now, t_s)
  # Clownfish
  var cx = int(clown_x)
  var cy = 15 + int(math.sin(t_s * 1.7) * 1.3)
  var fr = int(now / 220) % 2
  if fr == 0
    draw_rle_opt(cx, cy, CLOWN_A_RLE, CLOWN_W, clown_dir < 0)
  else
    draw_rle_opt(cx, cy, CLOWN_B_RLE, CLOWN_W, clown_dir < 0)
  end

  # Blue fish 1
  var bx = int(blue1_x)
  var by = 27 + int(math.sin(t_s * 2.2 + 1.3) * 1.2)
  fr = int(now / 160) % 2
  if fr == 0
    draw_rle_opt(bx, by, BLUE_A_RLE, BLUE_W, blue1_dir < 0)
  else
    draw_rle_opt(bx, by, BLUE_B_RLE, BLUE_W, blue1_dir < 0)
  end

  # Blue fish 2
  bx = int(blue2_x)
  by = 42 + int(math.sin(t_s * 2.0 + 2.6) * 1.2)
  fr = int(now / 160 + 1) % 2
  if fr == 0
    draw_rle_opt(bx, by, BLUE_A_RLE, BLUE_W, blue2_dir < 0)
  else
    draw_rle_opt(bx, by, BLUE_B_RLE, BLUE_W, blue2_dir < 0)
  end

  # Pufferfish
  var px = int(puffer_x)
  var py = 34 + int(math.sin(t_s * 1.3 + 4.0) * 1.2)
  fr = int(now / 260) % 2
  if fr == 0
    draw_rle_opt(px, py, PUFFER_A_RLE, PUFFER_W, puffer_dir < 0)
  else
    draw_rle_opt(px, py, PUFFER_B_RLE, PUFFER_W, puffer_dir < 0)
  end
end

def draw_sand()
  var i = 0
  var n = size(sand_runs)
  while i < n
    var r = sand_runs[i]
    cw_fill_rect(r[0], r[1], r[2], 1, r[3])
    i = i + 1
  end
  cw_draw_rle(0, 0, PEBBLE_RLE)
  cw_draw_rle(26, 52, STAR_RLE)
end

def draw_plants(now, t_s)
  var i = 0
  var n = size(plants)
  while i < n
    var p = plants[i]
    var px = p[0]
    var base_y = p[1]
    var segs = p[2]
    var phase = p[3]
    var col = p[4]
    var tip = p[5]
    var s = 0
    while s < segs
      var yy = base_y - s * 2
      var sway = math.sin(t_s * 1.2 + phase + s * 0.42) * (0.5 + s * 0.22)
      var xx = px + int(sway)
      var c = col
      if s >= segs - 2
        c = tip
      end
      cw_fill_rect(xx, yy - 1, 2, 2, c)
      if s % 3 == 1
        if (s + px) % 2 == 0
          cw_fill_rect(xx - 2, yy - 1, 2, 1, tip)
        else
          cw_fill_rect(xx + 2, yy - 1, 2, 1, tip)
        end
      end
      s = s + 1
    end
    i = i + 1
  end
end

def draw_crab(now)
  var cx = int(crab_x)
  var idx = cx + 6
  if idx < 0
    idx = 0
  elif idx > 63
    idx = 63
  end
  var cy = sand_y[idx] - 7
  var fr = int(now / 200) % 2
  if fr == 0
    cw_draw_rle(cx, cy, CRAB_A_RLE)
  else
    cw_draw_rle(cx, cy, CRAB_B_RLE)
  end
end

def draw_bubbles(t_s)
  var i = 0
  var n = size(bubbles)
  while i < n
    var b = bubbles[i]
    var by = int(b[1])
    if by >= 2 && by <= 53
      var bx = b[0] + int(math.sin(t_s * 2.2 + b[4]) * 1.2)
      if b[3] == 1
        cw_frame_rect(bx, by, 3, 3, BUBBLE)
        cw_pixel(bx, by, BUBBLE_HI)
      else
        cw_fill_rect(bx, by, 2, 2, BUBBLE)
        cw_pixel(bx, by, BUBBLE_HI)
      end
    end
    i = i + 1
  end
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 200 || dt < 0
    dt = 33
  end
  last_ms = now
  var dts = dt / 1000.0
  var t_s = now / 1000.0

  # Clownfish
  clown_x = clown_x + clown_dir * CLOWN_SPEED * dts
  if clown_x >= 64.0 - CLOWN_W - 1.0
    clown_x = 64.0 - CLOWN_W - 1.0
    clown_dir = -1
  elif clown_x <= 1.0
    clown_x = 1.0
    clown_dir = 1
  end

  # Blue fish 1
  blue1_x = blue1_x + blue1_dir * BLUE1_SPEED * dts
  if blue1_x >= 64.0 - BLUE_W - 1.0
    blue1_x = 64.0 - BLUE_W - 1.0
    blue1_dir = -1
  elif blue1_x <= 1.0
    blue1_x = 1.0
    blue1_dir = 1
  end

  # Blue fish 2
  blue2_x = blue2_x + blue2_dir * BLUE2_SPEED * dts
  if blue2_x >= 64.0 - BLUE_W - 1.0
    blue2_x = 64.0 - BLUE_W - 1.0
    blue2_dir = -1
  elif blue2_x <= 1.0
    blue2_x = 1.0
    blue2_dir = 1
  end

  # Pufferfish
  puffer_x = puffer_x + puffer_dir * PUFFER_SPEED * dts
  if puffer_x >= 64.0 - PUFFER_W - 1.0
    puffer_x = 64.0 - PUFFER_W - 1.0
    puffer_dir = -1
  elif puffer_x <= 1.0
    puffer_x = 1.0
    puffer_dir = 1
  end

  # Crab
  crab_x = crab_x + crab_dir * CRAB_SPEED * dts
  if crab_x >= CRAB_MAX_X
    crab_x = CRAB_MAX_X
    crab_dir = -1
  elif crab_x <= CRAB_MIN_X
    crab_x = CRAB_MIN_X
    crab_dir = 1
  end

  # Bubbles rise and wrap
  var i = 0
  var nb = size(bubbles)
  while i < nb
    var b = bubbles[i]
    b[1] = b[1] - b[2] * dts
    if b[1] < 2.0
      b[1] = 49.0
    end
    i = i + 1
  end

  draw_water()
  draw_rays(now)
  draw_sign()
  draw_fishes(now, t_s)
  draw_sand()
  draw_plants(now, t_s)
  draw_crab(now)
  draw_bubbles(t_s)
  draw_clock()
end
