# Aquarium clockface in Berry.
#
# Calm pixel-art underwater scene: deep-to-teal water with shimmering surface
# glints, soft swaying light shafts, drifting plankton and a tiny background
# school; a wavy sandy bottom with caustic patches, pebbles, a starfish and a
# swaying anemone; kelp and grass tufts, rising bubbles and a small cast of
# animated fish (clownfish, two blue fish, a puffer and a crab on the sand).
# A small wooden tank plaque in the top-left shows HH:MM in warm gold text with
# a drop shadow, leaving the water open above the fish.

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
var SURFACE_HI = cw_rgb(108, 196, 206)
var SURFACE_MID = cw_rgb(30, 108, 130)
var SAND_LIGHT = cw_rgb(246, 226, 172)
var ANEMONE_DARK = cw_rgb(130, 42, 86)
var ANEMONE_MID = cw_rgb(214, 88, 112)
var ANEMONE_HI = cw_rgb(255, 172, 160)
var BG_FISH = cw_rgb(46, 96, 122)
var CLOCK_SHADOW = 0x0000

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
var CLOWN_SPEED = 12.0
var BLUE1_SPEED = 15.0
var BLUE2_SPEED = 12.0
var PUFFER_SPEED = 9.0
var CRAB_SPEED = 4.8
var CRAB_MIN_X = 9.0
var CRAB_MAX_X = 27.0

# Runtime state
var last_ms = 0
var water_rows = []
var ray_cols = []
var ray_hi = []
var rays = []
var sand_y = []
var sand_runs = []
var sand_specks = []
var caustics = []
var plankton = []
var plankton_col = 0
var plants = []
var bubbles = []
var fizz = []
var fizz_src = 0
var next_fizz_ms = 0
var school_x = 68.0
var SCHOOL = [[0, 0, 0.0], [6, 2, 1.3], [12, -1, 2.6], [3, 4, 3.8]]
var ANEMONE_X = 45

var clown_x = 2.0
var clown_y = 17.5
var clown_ty = 28.0
var clown_depth_ms = 0
var clown_dir = 1
var clown_tail = 0.0
var blue1_x = 48.0
var blue1_y = 27.0
var blue1_ty = 16.0
var blue1_depth_ms = 0
var blue1_dir = -1
var blue1_tail = 0.0
var blue1_turn_ms = 0
var blue2_x = 12.0
var blue2_y = 39.0
var blue2_ty = 24.0
var blue2_depth_ms = 0
var blue2_dir = 1
var blue2_tail = 0.0
var puffer_x = 36.0
var puffer_y = 33.0
var puffer_ty = 19.0
var puffer_depth_ms = 0
var puffer_dir = -1
var puffer_tail = 0.0
var puffer_turn_ms = 0
var crab_x = 18.0
var crab_dir = 1
var crab_tail = 0.0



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

def steer_depth(y, ty, vmax, dts)
  var vy = (ty - y) * 1.4
  if vy > vmax
    vy = vmax
  elif vy < -vmax
    vy = -vmax
  end
  return y + vy * dts
end

def pick_depth(y, lo, hi)
  var mid = int((lo + hi) / 2.0)
  var ty = lo + cw_random(hi - lo + 1)
  if ty > y - 5.0 && ty < y + 5.0
    if y < mid
      ty = mid + 1 + cw_random(hi - mid)
    else
      ty = lo + cw_random(mid - lo + 1)
    end
  end
  return ty
end

def sand_col_at(x, y)
  var d = y - sand_y[x]
  if d <= 0
    return SAND_HI
  elif d >= 5
    return SAND_DARK
  end
  return SAND_MID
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

  # Soft light shafts: edge tint and bright core per row
  ray_cols = []
  ray_hi = []
  y = 0
  while y < 64
    ray_cols.push(cw_lerp_color(water_rows[y], RAY_TINT, 0.16))
    ray_hi.push(cw_lerp_color(water_rows[y], RAY_TINT, 0.31))
    y = y + 1
  end
  # x base, top y, bottom y, slope, sway phase
  rays = [
    [4.0, 5, 50, 0.26, 0.0],
    [24.0, 4, 48, 0.32, 2.1],
    [43.0, 7, 49, 0.24, 4.2]
  ]

  # Wavy sand surface height per x
  sand_y = []
  var x = 0
  while x < 64
    var sy = 51 + int(1.6 * math.sin(x * 0.19 + 0.5))
    sand_y.push(sy)
    x = x + 1
  end

  # Horizontal sand runs per row, colored by depth under the wavy surface
  sand_runs = []
  y = 49
  while y < 64
    x = 0
    while x < 64
      if sand_y[x] <= y
        var x0 = x
        var col = sand_col_at(x, y)
        x = x + 1
        while x < 64 && sand_y[x] <= y && sand_col_at(x, y) == col
          x = x + 1
        end
        sand_runs.push([x0, y, x - x0, col])
      else
        x = x + 1
      end
    end
    y = y + 1
  end

  # Static grain flecks on the sand
  sand_specks = []
  x = 2
  while x < 62
    if (x * 7 + x / 3) % 11 < 4
      var fy = sand_y[x] + 2 + ((x * 5) % 6)
      if fy < 62
        var sc = SAND_DARK
        if x % 3 == 0
          sc = SAND_HI
        end
        sand_specks.push([x, fy, sc])
      end
    end
    x = x + 1
  end

  # Animated caustic patches on the sand: base x, phase
  caustics = [
    [8.0, 0.3],
    [22.0, 1.4],
    [37.0, 2.7],
    [52.0, 4.1]
  ]

  # Drifting specks in the water column: x0, y0, speed, phase
  plankton = []
  var k = 0
  while k < 9
    plankton.push([(k * 19 + 7) % 64, 15 + ((k * 13 + 3) % 33), 2.0 + (k % 3) * 1.2, k * 0.8])
    k = k + 1
  end
  plankton_col = cw_lerp_color(water_rows[22], RAY_TINT, 0.42)

  # Seaweed plants: x, base_y, segments, phase, stem color, tip color
  plants = [
    [4, sand_y[5] + 1, 10, 0.0, PLANT_DARK, PLANT_MID],
    [9, sand_y[10] + 1, 7, 1.7, PLANT_MID, PLANT_HI],
    [21, sand_y[21] + 1, 4, 0.9, PLANT_DARK, PLANT_HI],
    [37, sand_y[37] + 1, 3, 3.4, PLANT_MID, PLANT_HI],
    [51, sand_y[52] + 1, 8, 2.9, PLANT_MID, PLANT_HI],
    [58, sand_y[59] + 1, 11, 4.1, PLANT_DARK, PLANT_MID]
  ]

  # Bubbles: x, y (real), speed px/s, big flag, phase
  bubbles = [
    [7.0, 46.0, 7.0, 1, 0.0],
    [10.0, 34.0, 8.0, 0, 1.4],
    [52.0, 47.0, 7.5, 1, 2.1],
    [55.0, 31.0, 9.0, 0, 3.3],
    [30.0, 48.0, 6.0, 0, 4.2],
    [33.0, 27.0, 8.5, 0, 5.0],
    [47.0, 44.0, 7.0, 0, 2.8],
    [60.0, 39.0, 8.0, 1, 4.6]
  ]

  fizz = []
  fizz_src = 0
  next_fizz_ms = cw_millis() + 1200
  school_x = 68.0

  var t0 = cw_millis()
  clown_x = 2.0
  clown_y = 17.5
  clown_ty = 28.0
  clown_depth_ms = t0 + 2400
  clown_dir = 1
  clown_tail = 0.0
  blue1_x = 48.0
  blue1_y = 27.0
  blue1_ty = 16.0
  blue1_depth_ms = t0 + 1800
  blue1_dir = -1
  blue1_tail = 0.0
  blue1_turn_ms = t0 + 2800
  blue2_x = 12.0
  blue2_y = 39.0
  blue2_ty = 24.0
  blue2_depth_ms = t0 + 3000
  blue2_dir = 1
  blue2_tail = 2.0
  puffer_x = 36.0
  puffer_y = 33.0
  puffer_ty = 19.0
  puffer_depth_ms = t0 + 3600
  puffer_dir = -1
  puffer_tail = 1.0
  puffer_turn_ms = t0 + 5200
  crab_x = 18.0
  crab_dir = 1
  crab_tail = 0.0

  cw_clear(WATER_TOP)
end

def draw_water(now, t_s)
  var y = 0
  while y < 52
    cw_fill_rect(0, y, 64, 1, water_rows[y])
    y = y + 1
  end
  # Shimmering surface glints drifting across the top rows
  var drift = int(t_s * 6.0)
  var tick = int(now / 190)
  var i = 0
  while i < 5
    var sx = (i * 15 + drift) % 64
    var sy = (i + tick) % 2
    cw_fill_rect(sx, sy, 4, 1, SURFACE_MID)
    cw_fill_rect(sx + 1, sy, 1, 1, SURFACE_HI)
    i = i + 1
  end
end

def draw_rays(now, t_s)
  var tick = int(now / 130)
  var i = 0
  var nr = size(rays)
  while i < nr
    var r = rays[i]
    var base = r[0]
    var y0 = r[1]
    var y1 = r[2]
    var slope = r[3]
    var phase = r[4]
    var sway = math.sin(t_s * (0.42 + i * 0.13) + phase)
    var y = y0
    while y <= y1
      var d = y - y0
      var x = base + int(d * slope + sway * (0.6 + d * 0.045))
      var w = 3 + int(d / 15.0)
      if (y + tick + i) % 17 != 0
        cw_fill_rect(x, y, w, 1, ray_cols[y])
        if (y + tick * 2 + i) % 3 != 0
          cw_fill_rect(x + 1, y, 1, 1, ray_hi[y])
        end
      end
      y = y + 1
    end
    i = i + 1
  end
end

def draw_plankton(t_s)
  var i = 0
  var n = size(plankton)
  while i < n
    var p = plankton[i]
    var px = (p[0] + int(t_s * p[2])) % 64
    var py = p[1] + int(math.sin(t_s * 0.9 + p[3]) * 1.5)
    if py > 1 && py < 50
      cw_pixel(px, py, plankton_col)
    end
    i = i + 1
  end
end

def draw_school(now, t_s)
  var sx = int(school_x)
  var i = 0
  var n = size(SCHOOL)
  while i < n
    var f = SCHOOL[i]
    var fx = sx + f[0]
    var fy = 21 + f[1] + int(math.sin(t_s * 1.6 + f[2]) * 1.0)
    if fx >= -4 && fx < 64 && fy > 0 && fy < 50
      var wig = int(now / 260 + i) % 2
      cw_fill_rect(fx, fy, 3, 2, BG_FISH)
      cw_fill_rect(fx + 3, fy - 1 + wig, 1, 2, BG_FISH)
      cw_pixel(fx, fy + 1, water_rows[fy + 1])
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
def draw_clock()
  var hh = cw_hour()
  var mm = cw_minute()
  cw_digits("arcade", 5, 3, hh, 2, TEXT_COL, CLOCK_SHADOW)
  var ccol = cw_rgb(112, 88, 42)
  if (cw_millis() % 1000) < 500
    ccol = TEXT_COL
  end
  cw_fill_rect(17, 4, 2, 2, ccol)
  cw_fill_rect(17, 7, 2, 2, ccol)
  cw_digits("arcade", 20, 3, mm, 2, TEXT_COL, CLOCK_SHADOW)
end

def draw_fishes()
  # Clownfish
  var cx = int(clown_x)
  var cy = int(clown_y)
  var fr = int(clown_tail) % 2
  if fr == 0
    draw_rle_opt(cx, cy, CLOWN_A_RLE, CLOWN_W, clown_dir < 0)
  else
    draw_rle_opt(cx, cy, CLOWN_B_RLE, CLOWN_W, clown_dir < 0)
  end

  # Blue fish 1
  var bx = int(blue1_x)
  var by = int(blue1_y)
  fr = int(blue1_tail) % 2
  if fr == 0
    draw_rle_opt(bx, by, BLUE_A_RLE, BLUE_W, blue1_dir < 0)
  else
    draw_rle_opt(bx, by, BLUE_B_RLE, BLUE_W, blue1_dir < 0)
  end

  # Blue fish 2
  bx = int(blue2_x)
  by = int(blue2_y)
  var fr2 = int(blue2_tail) % 2
  if fr2 == 0
    draw_rle_opt(bx, by, BLUE_A_RLE, BLUE_W, blue2_dir < 0)
  else
    draw_rle_opt(bx, by, BLUE_B_RLE, BLUE_W, blue2_dir < 0)
  end

  # Pufferfish
  var px = int(puffer_x)
  var py = int(puffer_y)
  fr = int(puffer_tail) % 2
  if fr == 0
    draw_rle_opt(px, py, PUFFER_A_RLE, PUFFER_W, puffer_dir < 0)
  else
    draw_rle_opt(px, py, PUFFER_B_RLE, PUFFER_W, puffer_dir < 0)
  end
end

def draw_sand(t_s)
  var i = 0
  var n = size(sand_runs)
  while i < n
    var r = sand_runs[i]
    cw_fill_rect(r[0], r[1], r[2], 1, r[3])
    i = i + 1
  end
  # Animated light caustics sliding over the sand
  i = 0
  while i < size(caustics)
    var c = caustics[i]
    var cx = int(c[0] + math.sin(t_s * 0.55 + c[1]) * 7.0)
    if cx < 0
      cx = 0
    elif cx > 61
      cx = 61
    end
    var cy = sand_y[cx] + 1
    cw_fill_rect(cx, cy, 3, 1, SAND_LIGHT)
    cw_fill_rect(cx + 3, cy + 1, 1, 1, SAND_HI)
    i = i + 1
  end
  # Grain flecks
  i = 0
  while i < size(sand_specks)
    var sp = sand_specks[i]
    cw_pixel(sp[0], sp[1], sp[2])
    i = i + 1
  end
  cw_draw_rle(0, 0, PEBBLE_RLE)
  cw_draw_rle(26, 52, STAR_RLE)
end

def draw_anemone(t_s)
  var base_x = ANEMONE_X
  var base_y = sand_y[base_x] + 1
  var i = 0
  while i < 4
    var off = -3 + i * 2
    var h = 5 + ((i * 3 + 1) % 4)
    var phase = t_s * 1.6 + i * 0.85
    var y = base_y - 1
    var s = 0
    while s < h
      var frac = (s + 1) / h
      var xx = base_x + off + int((off * 0.3 + math.sin(phase) * 1.2) * frac)
      var c = ANEMONE_MID
      if s >= h - 2
        c = ANEMONE_HI
      elif s == 0
        c = ANEMONE_DARK
      end
      cw_fill_rect(xx, y, 1, 1, c)
      y = y - 1
      s = s + 1
    end
    i = i + 1
  end
  cw_fill_rect(base_x - 3, base_y - 1, 7, 2, ANEMONE_DARK)
  cw_fill_rect(base_x - 3, base_y - 1, 7, 1, ANEMONE_MID)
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
    var top_x = px
    var top_y = base_y
    var gust = 0.78 + 0.34 * math.sin(t_s * 0.31 + phase * 0.6)
    var speed = 0.92 + ((px * 7) % 5) * 0.09
    while s < segs
      var yy = base_y - s * 2
      var sway = math.sin(t_s * speed + phase + s * 0.4) * (0.4 + s * 0.21) * gust
      var xx = px + int(sway)
      var c = col
      if s >= segs - 2
        c = tip
      end
      cw_fill_rect(xx, yy - 1, 2, 2, c)
      if s % 3 == 1
        var leaf_c = col
        if s >= segs - 3
          leaf_c = tip
        end
        if (s + px) % 2 == 0
          cw_fill_rect(xx - 3, yy - 1, 3, 1, leaf_c)
        else
          cw_fill_rect(xx + 2, yy - 1, 3, 1, leaf_c)
        end
      end
      top_x = xx
      top_y = yy - 2
      s = s + 1
    end
    cw_pixel(top_x, top_y, tip)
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
  var fr = int(crab_tail) % 2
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
  # Small bubbles released by the fish
  i = 0
  while i < size(fizz)
    var fb = fizz[i]
    var by = int(fb[1])
    if by >= 2 && by <= 53
      var bx = int(fb[0] + math.sin(t_s * 3.0 + fb[2]) * 1.2)
      cw_fill_rect(bx, by, 2, 2, BUBBLE)
      cw_pixel(bx, by, BUBBLE_HI)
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

  # Background school drifts with slow speed pulses
  var p = 0.5 + 0.5 * math.sin(t_s * 0.4 + 1.0)
  school_x = school_x - (2.8 + 4.4 * p * p) * dts
  if school_x < -22.0
    school_x = 68.0
  end

  # Clownfish: calm cruiser that pauses to hover and changes depth now and then
  p = 0.5 + 0.5 * math.sin(t_s * 0.7 + 0.3)
  var spd = 0.15 + 1.15 * p * p
  if now >= clown_depth_ms
    clown_depth_ms = now + 2600 + cw_random(3600)
    clown_ty = pick_depth(clown_y, 13, 39)
  end
  clown_y = steer_depth(clown_y, clown_ty, 5.5, dts)
  clown_tail = clown_tail + (spd * 4.5 + 0.8) * dts
  clown_x = clown_x + clown_dir * CLOWN_SPEED * spd * dts
  if clown_x >= 64.0 - CLOWN_W - 1.0
    clown_x = 64.0 - CLOWN_W - 1.0
    clown_dir = -1
  elif clown_x <= 1.0
    clown_x = 1.0
    clown_dir = 1
  end

  # Blue fish 1: darting sprints with quick turns and depth dives
  p = 0.5 + 0.5 * math.sin(t_s * 1.15 + 1.0)
  spd = 0.12 + 1.45 * p * p * p
  if now >= blue1_depth_ms
    blue1_depth_ms = now + 2200 + cw_random(2600)
    blue1_ty = pick_depth(blue1_y, 13, 42)
  end
  blue1_y = steer_depth(blue1_y, blue1_ty, 8.0, dts)
  blue1_tail = blue1_tail + (spd * 6.2 + 0.7) * dts
  blue1_x = blue1_x + blue1_dir * BLUE1_SPEED * spd * dts
  if blue1_x >= 64.0 - BLUE_W - 1.0
    blue1_x = 64.0 - BLUE_W - 1.0
    blue1_dir = -1
  elif blue1_x <= 1.0
    blue1_x = 1.0
    blue1_dir = 1
  end
  if now >= blue1_turn_ms
    blue1_turn_ms = now + 3500 + cw_random(4500)
    if blue1_x > 8.0 && blue1_x < 44.0
      blue1_dir = -blue1_dir
    end
  end

  # Blue fish 2: relaxed cruiser with long glides and slow depth changes
  p = 0.5 + 0.5 * math.sin(t_s * 0.55 + 2.2)
  spd = 0.3 + 0.8 * p * p
  if now >= blue2_depth_ms
    blue2_depth_ms = now + 3200 + cw_random(4200)
    blue2_ty = pick_depth(blue2_y, 13, 42)
  end
  blue2_y = steer_depth(blue2_y, blue2_ty, 4.5, dts)
  blue2_tail = blue2_tail + (spd * 3.6 + 0.8) * dts
  blue2_x = blue2_x + blue2_dir * BLUE2_SPEED * spd * dts
  if blue2_x >= 64.0 - BLUE_W - 1.0
    blue2_x = 64.0 - BLUE_W - 1.0
    blue2_dir = -1
  elif blue2_x <= 1.0
    blue2_x = 1.0
    blue2_dir = 1
  end

  # Pufferfish: lazy hover-heavy drifter with occasional turns and depth shifts
  p = 0.5 + 0.5 * math.sin(t_s * 0.45 + 4.0)
  spd = 0.05 + 1.1 * p * p
  if now >= puffer_depth_ms
    puffer_depth_ms = now + 3000 + cw_random(4500)
    puffer_ty = pick_depth(puffer_y, 13, 37)
  end
  puffer_y = steer_depth(puffer_y, puffer_ty, 3.8, dts)
  puffer_tail = puffer_tail + (spd * 5.5 + 0.8) * dts
  puffer_x = puffer_x + puffer_dir * PUFFER_SPEED * spd * dts
  if puffer_x >= 64.0 - PUFFER_W - 1.0
    puffer_x = 64.0 - PUFFER_W - 1.0
    puffer_dir = -1
  elif puffer_x <= 1.0
    puffer_x = 1.0
    puffer_dir = 1
  end
  if now >= puffer_turn_ms
    puffer_turn_ms = now + 5200 + cw_random(5000)
    if puffer_x > 8.0 && puffer_x < 44.0
      puffer_dir = -puffer_dir
    end
  end

  # Crab: scuttles in quick bursts, then rests for a moment
  p = 0.5 + 0.5 * math.sin(t_s * 1.5 + 0.6)
  spd = 0.0
  if p > 0.35
    spd = (p - 0.35) * 2.2
  end
  crab_tail = crab_tail + (spd * 4.0 + 0.3) * dts
  crab_x = crab_x + crab_dir * CRAB_SPEED * spd * dts
  if crab_x >= CRAB_MAX_X
    crab_x = CRAB_MAX_X
    crab_dir = -1
  elif crab_x <= CRAB_MIN_X
    crab_x = CRAB_MIN_X
    crab_dir = 1
  end

  # A fish puffs out a small bubble every couple of seconds
  if now >= next_fizz_ms
    var mx = 0
    var my = 0
    if fizz_src % 2 == 0
      mx = int(clown_x)
      if clown_dir > 0
        mx = mx + CLOWN_W - 1
      end
      my = int(clown_y) + 2
      fizz.push([mx * 1.0, my * 1.0, 0.0])
    else
      mx = int(puffer_x)
      if puffer_dir > 0
        mx = mx + PUFFER_W - 1
      end
      my = int(puffer_y) + 3
      fizz.push([mx * 1.0, my * 1.0, 0.0])
    end
    fizz_src = fizz_src + 1
    next_fizz_ms = now + 1300 + cw_random(1100)
    if size(fizz) > 10
      fizz.remove(0)
    end
  end

  # Bubbles rise and wrap
  var i = 0
  var nb = size(bubbles)
  while i < nb
    var b = bubbles[i]
    b[1] = b[1] - b[2] * (0.78 + 0.28 * math.sin(t_s * 1.3 + b[4])) * dts
    if b[1] < 2.0
      b[1] = 49.0
    end
    i = i + 1
  end

  # Fish bubbles rise and pop at the surface
  i = 0
  while i < size(fizz)
    var fb = fizz[i]
    fb[1] = fb[1] - (4.5 + 1.5 * math.sin(t_s * 2.0 + fb[2] * 3.0)) * dts
    fb[2] = fb[2] + dts
    if fb[1] < 2.0
      fizz.remove(i)
    else
      i = i + 1
    end
  end

  draw_water(now, t_s)
  draw_rays(now, t_s)
  draw_plankton(t_s)
  draw_school(now, t_s)
  draw_fishes()
  draw_sand(t_s)
  draw_anemone(t_s)
  draw_plants(now, t_s)
  draw_crab(now)
  draw_bubbles(t_s)
  draw_sign()
  draw_clock()
end
