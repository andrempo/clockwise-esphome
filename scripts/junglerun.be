# Jungle Run clockface in Berry.
#
# Classic jungle-adventure homage: a parallax jungle scrolls past (black
# hidden access passages, dim far foliage, brown tree trunks, leafy canopy and
# hanging vines), while a cute khaki-hatted explorer runs along the path,
# grabs a hanging vine to swing over a blue-green crocodile pond, hops a rolling
# log, leaps over a shimmering quicksand pit, and snatches a twinkling gold sack.
# The course loops seamlessly (one world period every ~6.8s).
#
# Time is deliberately understated: a tiny size-1 HH:MM readout carved on an
# ancient stone plaque in the top-left corner with a blinking amber colon.
# A tiny gold-sack icon in the top-right glints when treasure is collected.
# All play stays above y=54; the jungle floor fills the bottom notification
# strip.

import math
import string

# --- Palette (RGB565) -------------------------------------------------------
var C_BG_DEEP = 0x00C1
var C_FAR_LEAF = 0x09A3
var C_FAR_LEAF2 = 0x1243
var C_FAR_TRUNK = 0x20E2
var C_BLACK = 0x0000
var C_TRUNK_DARK = 0x30C1
var C_TRUNK_MID = 0x61C3
var C_TRUNK_LIGHT = 0x92C5
var C_CANOPY_DARK = 0x0962
var C_CANOPY = 0x1203
var C_LEAF = 0x1B04
var C_LEAF_BRIGHT = 0x44E6
var C_VINE = 0x33A5
var C_GRASS_DARK = 0x11E2
var C_GRASS = 0x2364
var C_GRASS_LIGHT = 0x5526
var C_DIRT = 0x4983
var C_DIRT_LIGHT = 0x7244
var C_DIRT_DARK = 0x28E1
var C_WATER_DARK = 0x098C
var C_WATER = 0x12B1
var C_WATER_LIGHT = 0x4D19
var C_WATER_EDGE = 0x867C
var C_CROC_DARK = 0x0A47
var C_CROC_GREEN = 0x244B
var C_CROC_LIGHT = 0x7E71
var C_TEETH = 0xFFFC
var C_EYE = 0xFEA7
var C_MOUTH = 0x60A2
var C_SAND_DARK = 0x8B04
var C_SAND = 0xCD28
var C_SAND_LIGHT = 0xF6AE
var C_SAND_SHINE = 0xFFD9
var C_SAND_DEEP = 0x3902
var C_LOG_DARK = 0x4102
var C_LOG_MID = 0x7224
var C_LOG_LIGHT = 0xA367
var C_LOG_END = 0xD56E
var C_HAT = 0xFFBC
var C_HAIR = 0x61A3
var C_SKIN = 0xF52D
var C_SKIN_D = 0xCBA8
var C_SHIRT = 0xF3A5
var C_SHIRT_D = 0xBA63
var C_PANTS = 0xCDAE
var C_BELT = 0x4163
var C_GOLD = 0xFE26
var C_GOLD_LIGHT = 0xFF94
var C_GOLD_DARK = 0xAB62
var C_TIE = 0x8264
var C_PLAQUE = 0x39C6
var C_PLAQUE_LIGHT = 0x734B
var C_PLAQUE_DARK = 0x18E3
var C_TIME = 0xFFBA
var C_COLON = 0xFD86
var C_COLON_DIM = 0x7AA4

# --- Layout / timing --------------------------------------------------------
var PI = 3.14159265
var LOOP_W = 216.0          # world loop length in px (~6.75s at SPEED)
var SPEED = 32.0            # ground scroll speed, px/s
var EXPLORER_SCREEN_X = 14.0
var EXPLORER_TOP = 40       # sprite top when feet rest on ground y=50
var POND_X = 48.0
var POND_W = 36
var LOG_X = 102.0
var LOG_W = 14
var SAND_X = 134.0
var SAND_W = 22
var TREASURE_X = 178.0
var TREASURE_PICK = 178.0
var GROUND_Y = 50

# --- Explorer sprites: 9x11 rect runs [dx, dy, w, h, color] -----------------
var EXPLORER_RUN_A_RLE = [
  3, 0, 4, 1, C_HAT, 2, 1, 5, 1, C_HAT, 0, 2, 9, 1, C_HAT, 2, 3, 1, 1, C_HAIR,
  3, 3, 3, 1, C_SKIN, 6, 3, 1, 1, C_BLACK, 7, 3, 1, 1, C_SKIN, 2, 4, 1, 1, C_HAIR,
  3, 4, 4, 1, C_SKIN, 7, 4, 1, 1, C_SKIN_D, 1, 5, 1, 1, C_BELT, 2, 5, 5, 1, C_SHIRT,
  7, 5, 1, 1, C_SKIN, 1, 6, 1, 1, C_BELT, 2, 6, 2, 1, C_SHIRT, 4, 6, 1, 1, C_SHIRT_D,
  5, 6, 2, 1, C_SHIRT, 2, 7, 5, 1, C_BELT, 2, 8, 5, 1, C_PANTS, 1, 9, 2, 1, C_PANTS,
  6, 9, 2, 1, C_PANTS, 0, 10, 2, 1, C_BELT, 6, 10, 2, 1, C_BELT,
]

var EXPLORER_RUN_B_RLE = [
  3, 0, 4, 1, C_HAT, 2, 1, 5, 1, C_HAT, 0, 2, 9, 1, C_HAT, 2, 3, 1, 1, C_HAIR,
  3, 3, 3, 1, C_SKIN, 6, 3, 1, 1, C_BLACK, 7, 3, 1, 1, C_SKIN, 2, 4, 1, 1, C_HAIR,
  3, 4, 4, 1, C_SKIN, 7, 4, 1, 1, C_SKIN_D, 1, 5, 1, 1, C_BELT, 2, 5, 5, 1, C_SHIRT,
  7, 5, 1, 1, C_SKIN, 1, 6, 1, 1, C_BELT, 2, 6, 2, 1, C_SHIRT, 4, 6, 1, 1, C_SHIRT_D,
  5, 6, 2, 1, C_SHIRT, 2, 7, 5, 1, C_BELT, 2, 8, 5, 1, C_PANTS, 2, 9, 5, 1, C_PANTS,
  1, 10, 2, 1, C_BELT, 5, 10, 2, 1, C_BELT,
]

var EXPLORER_JUMP_RLE = [
  3, 0, 4, 1, C_HAT, 2, 1, 5, 1, C_HAT, 0, 2, 9, 1, C_HAT, 2, 3, 1, 1, C_HAIR,
  3, 3, 3, 1, C_SKIN, 6, 3, 1, 1, C_BLACK, 7, 3, 1, 1, C_SKIN, 2, 4, 1, 1, C_HAIR,
  3, 4, 4, 1, C_SKIN, 7, 4, 1, 1, C_SKIN_D, 0, 5, 1, 1, C_SKIN, 1, 5, 1, 1, C_BELT,
  2, 5, 5, 1, C_SHIRT, 7, 5, 1, 1, C_SKIN, 1, 6, 1, 1, C_BELT, 2, 6, 2, 1, C_SHIRT,
  4, 6, 1, 1, C_SHIRT_D, 5, 6, 2, 1, C_SHIRT, 2, 7, 5, 1, C_BELT, 1, 8, 7, 1, C_PANTS,
  0, 9, 3, 1, C_PANTS, 6, 9, 3, 1, C_PANTS, 0, 10, 2, 1, C_BELT, 7, 10, 2, 1, C_BELT,
]

var EXPLORER_SWING_RLE = [
  3, 0, 4, 1, C_HAT, 8, 0, 1, 1, C_SKIN, 2, 1, 5, 1, C_HAT, 8, 1, 1, 1, C_SKIN,
  0, 2, 8, 1, C_HAT, 8, 2, 1, 1, C_SKIN, 2, 3, 1, 1, C_HAIR, 3, 3, 3, 1, C_SKIN,
  6, 3, 1, 1, C_BLACK, 7, 3, 2, 1, C_SKIN, 2, 4, 1, 1, C_HAIR, 3, 4, 4, 1, C_SKIN,
  7, 4, 1, 1, C_SKIN_D, 8, 4, 1, 1, C_SKIN, 1, 5, 1, 1, C_BELT, 2, 5, 5, 1, C_SHIRT,
  7, 5, 1, 1, C_SKIN, 1, 6, 1, 1, C_BELT, 2, 6, 2, 1, C_SHIRT, 4, 6, 1, 1, C_SHIRT_D,
  5, 6, 2, 1, C_SHIRT, 2, 7, 5, 1, C_BELT, 2, 8, 5, 1, C_PANTS, 1, 9, 6, 1, C_PANTS,
  0, 10, 3, 1, C_BELT, 5, 10, 2, 1, C_BELT,
]

# --- Scrolling layer tiles (64px period, flat [x, y, w, h, color] runs) -----
# Far jungle backdrop: black hidden access passages, dim foliage, distant trees.
var FAR_RUNS = [
  9, 19, 5, 1, C_BLACK, 8, 20, 7, 2, C_BLACK, 7, 22, 9, 29, C_BLACK,
  43, 24, 3, 1, C_BLACK, 42, 25, 5, 1, C_BLACK, 41, 26, 7, 25, C_BLACK,
  20, 29, 8, 2, C_FAR_LEAF, 19, 31, 10, 3, C_FAR_LEAF, 20, 34, 8, 4, C_FAR_LEAF,
  22, 38, 5, 6, C_FAR_LEAF, 22, 31, 4, 2, C_FAR_LEAF2, 24, 35, 3, 3, C_FAR_LEAF2,
  52, 25, 8, 2, C_FAR_LEAF, 51, 27, 10, 3, C_FAR_LEAF, 53, 30, 7, 4, C_FAR_LEAF,
  55, 34, 4, 5, C_FAR_LEAF, 54, 27, 4, 2, C_FAR_LEAF2, 56, 31, 3, 3, C_FAR_LEAF2,
  31, 16, 2, 35, C_FAR_TRUNK, 28, 13, 8, 3, C_FAR_LEAF2, 27, 16, 10, 2, C_FAR_LEAF,
  61, 18, 2, 33, C_FAR_TRUNK, 58, 15, 7, 3, C_FAR_LEAF2,
]

# Canopy leaf clusters and hanging decorative vines along the top.
var CANOPY_RUNS = [
  0, 4, 12, 4, C_CANOPY, 2, 7, 9, 3, C_LEAF, 0, 9, 4, 3, C_CANOPY,
  3, 10, 3, 2, C_LEAF_BRIGHT,
  12, 5, 10, 3, C_CANOPY, 14, 7, 8, 4, C_LEAF, 13, 10, 4, 2, C_CANOPY,
  17, 10, 3, 2, C_LEAF_BRIGHT,
  22, 9, 1, 11, C_CANOPY, 23, 14, 2, 1, C_LEAF, 21, 17, 2, 1, C_LEAF,
  26, 4, 12, 4, C_CANOPY, 28, 7, 9, 3, C_LEAF, 29, 9, 6, 3, C_CANOPY,
  31, 8, 4, 1, C_LEAF_BRIGHT, 33, 9, 1, 9, C_CANOPY, 34, 13, 2, 1, C_LEAF,
  40, 8, 1, 13, C_CANOPY, 41, 13, 2, 1, C_LEAF, 39, 16, 2, 1, C_LEAF,
  41, 20, 2, 1, C_LEAF,
  44, 5, 10, 3, C_CANOPY, 46, 7, 8, 4, C_LEAF, 45, 10, 4, 2, C_CANOPY,
  50, 9, 4, 2, C_LEAF_BRIGHT,
  56, 4, 9, 4, C_CANOPY, 57, 8, 8, 3, C_LEAF,
]

# Scrolling path details: grass tufts, grass highlights, dirt pebbles.
var GROUND_RUNS = [
  2, 49, 1, 1, C_GRASS_LIGHT, 3, 48, 1, 2, C_GRASS_LIGHT,
  17, 49, 2, 1, C_GRASS_LIGHT, 32, 49, 1, 1, C_GRASS_LIGHT,
  48, 48, 1, 2, C_GRASS_LIGHT, 49, 49, 2, 1, C_GRASS_LIGHT,
  61, 49, 1, 1, C_GRASS_LIGHT,
  5, 50, 4, 1, C_GRASS_LIGHT, 20, 51, 3, 1, C_GRASS_DARK,
  36, 50, 5, 1, C_GRASS_LIGHT, 47, 51, 4, 1, C_GRASS_DARK,
  57, 50, 3, 1, C_GRASS_LIGHT,
  9, 55, 4, 1, C_DIRT_LIGHT, 24, 58, 3, 1, C_DIRT_DARK,
  30, 54, 2, 2, C_DIRT_LIGHT, 39, 56, 5, 1, C_DIRT_DARK,
  50, 60, 3, 1, C_DIRT_LIGHT, 58, 55, 2, 2, C_DIRT_DARK,
  14, 62, 4, 1, C_DIRT_LIGHT,
]

# --- Runtime state (fresh VM per activation, reset in setup()) --------------
var last_ms = 0
var scroll = 0.0
var elapsed = 0.0

def draw_runs(runs, x, y)
  var i = 0
  var n = size(runs)
  while i < n
    cw_fill_rect(x + runs[i], y + runs[i + 1], runs[i + 2], runs[i + 3], runs[i + 4])
    i = i + 5
  end
end

def draw_layer(runs, off)
  var i = 0
  var n = size(runs)
  while i < n
    var x = runs[i] - off
    if x < 0
      x = x + 64
    end
    var y = runs[i + 1]
    var w = runs[i + 2]
    var h = runs[i + 3]
    var c = runs[i + 4]
    cw_fill_rect(x, y, w, h, c)
    if x + w > 64
      cw_fill_rect(x - 64, y, w, h, c)
    end
    i = i + 5
  end
end

def draw_trunk(x)
  cw_fill_rect(x + 1, 12, 5, 38, C_TRUNK_MID)
  cw_fill_rect(x, 12, 1, 38, C_TRUNK_DARK)
  cw_fill_rect(x + 6, 13, 1, 37, C_TRUNK_LIGHT)
  cw_fill_rect(x - 1, 47, 9, 3, C_TRUNK_MID)
  cw_fill_rect(x - 1, 49, 9, 1, C_TRUNK_DARK)
  cw_fill_rect(x + 2, 21, 4, 1, C_TRUNK_LIGHT)
  cw_fill_rect(x + 3, 31, 3, 1, C_TRUNK_DARK)
  cw_fill_rect(x + 2, 40, 4, 1, C_TRUNK_LIGHT)
end

def draw_trunk_wrap(tx, off)
  var x = tx - off
  if x < -1
    x = x + 64
  end
  if x >= 63
    x = x - 64
  end
  draw_trunk(x)
  if x < 0
    draw_trunk(x + 64)
  elif x + 8 > 64
    draw_trunk(x - 64)
  end
end

def feature_x(wx, phase)
  var sx = wx - phase
  if sx < -48.0
    sx = sx + LOOP_W
  elif sx >= 168.0
    sx = sx - LOOP_W
  end
  return sx
end

def draw_croc(x, y, jaw)
  # Mouth interior behind the jaws.
  if jaw > 0
    cw_fill_rect(x + 1, y + 3, 7, jaw, C_MOUTH)
  end
  # Body (back and submerged belly) plus raised tail.
  cw_fill_rect(x + 8, y + 2, 10, 3, C_CROC_GREEN)
  cw_fill_rect(x + 8, y + 5, 10, 2, C_CROC_DARK)
  cw_fill_rect(x + 18, y + 2, 3, 2, C_CROC_GREEN)
  cw_fill_rect(x + 20, y + 1, 2, 1, C_CROC_LIGHT)
  # Back scutes.
  cw_fill_rect(x + 10, y + 1, 2, 1, C_CROC_LIGHT)
  cw_fill_rect(x + 13, y + 1, 2, 1, C_CROC_LIGHT)
  cw_fill_rect(x + 16, y + 1, 2, 1, C_CROC_LIGHT)
  # Head: skull, snout, nostril highlight, eye.
  cw_fill_rect(x + 4, y + 0, 6, 3, C_CROC_GREEN)
  cw_fill_rect(x + 0, y + 1, 5, 2, C_CROC_GREEN)
  cw_fill_rect(x + 0, y + 1, 2, 1, C_CROC_LIGHT)
  cw_fill_rect(x + 7, y + 0, 1, 1, C_EYE)
  # Teeth on the upper jaw.
  cw_fill_rect(x + 1, y + 2, 1, 1, C_TEETH)
  cw_fill_rect(x + 3, y + 2, 1, 1, C_TEETH)
  # Lower jaw, hinged under the skull.
  cw_fill_rect(x + 1, y + 3 + jaw, 7, 2, C_CROC_LIGHT)
  if jaw >= 2
    cw_fill_rect(x + 2, y + 3 + jaw - 1, 1, 1, C_TEETH)
    cw_fill_rect(x + 5, y + 3 + jaw - 1, 1, 1, C_TEETH)
  end
end

def draw_pond(sx, t)
  var x = int(sx)
  cw_fill_rect(x, 50, POND_W, 12, C_WATER_DARK)
  cw_fill_rect(x, 50, POND_W, 1, C_WATER_EDGE)
  cw_fill_rect(x, 51, POND_W, 2, C_WATER)
  # Moving wave glints.
  var w1 = int(t * 13.0) % 28
  var w2 = (w1 + 14) % 28
  cw_fill_rect(x + 3 + w1, 52, 4, 1, C_WATER_LIGHT)
  cw_fill_rect(x + 3 + w2, 53, 3, 1, C_WATER_LIGHT)
  # Pond banks.
  cw_fill_rect(x, 50, 1, 12, C_DIRT_DARK)
  cw_fill_rect(x + POND_W - 1, 50, 1, 12, C_DIRT_DARK)
  # Snapping crocodile (faces left, toward the incoming explorer).
  var jaw = int(2.0 + 2.0 * math.sin(t * 6.5))
  if jaw < 0
    jaw = 0
  elif jaw > 4
    jaw = 4
  end
  draw_croc(x + 8, 46, jaw)
end

def draw_log(sx, t)
  var x = int(sx)
  # Rounded bark body (14 wide x 6 tall, resting on the path at y=50).
  cw_fill_rect(x + 2, 44, LOG_W - 4, 1, C_LOG_LIGHT)
  cw_fill_rect(x + 1, 45, LOG_W - 2, 1, C_LOG_LIGHT)
  cw_fill_rect(x + 1, 46, LOG_W - 2, 2, C_LOG_MID)
  cw_fill_rect(x + 1, 48, LOG_W - 2, 1, C_LOG_DARK)
  cw_fill_rect(x + 2, 49, LOG_W - 4, 1, C_LOG_DARK)
  # Cut end-grain face on the left with a ring and center highlight.
  cw_fill_rect(x + 1, 45, 2, 1, C_LOG_END)
  cw_fill_rect(x, 46, 4, 2, C_LOG_END)
  cw_fill_rect(x + 1, 48, 2, 1, C_LOG_END)
  cw_fill_rect(x + 1, 46, 2, 2, C_LOG_MID)
  cw_pixel(x + 1, 46, C_LOG_LIGHT)
  # Bark highlights and rolling grooves (slide along the log as it rolls).
  cw_fill_rect(x + 6, 44, 4, 1, C_LOG_END)
  var g = int(t * 26.0) % 8
  cw_fill_rect(x + 5 + g, 46, 2, 2, C_LOG_DARK)
  cw_fill_rect(x + 5 + ((g + 4) % 8), 47, 1, 2, C_LOG_DARK)
  cw_fill_rect(x + 6 + ((g + 2) % 6), 45, 2, 1, C_LOG_LIGHT)
end

def draw_quicksand(sx, t)
  var x = int(sx)
  # Shimmering golden quicksand funnel carved into the path.
  cw_fill_rect(x, 50, SAND_W, 13, C_SAND_DARK)
  cw_fill_rect(x, 50, SAND_W, 1, C_SAND)
  cw_fill_rect(x + 1, 51, SAND_W - 2, 2, C_SAND)
  cw_fill_rect(x + 3, 53, SAND_W - 6, 2, C_SAND)
  cw_fill_rect(x + 6, 55, SAND_W - 12, 2, C_SAND)
  cw_fill_rect(x + 8, 57, SAND_W - 16, 3, C_SAND_DEEP)
  cw_fill_rect(x + 10, 57, 2, 5, C_BLACK)
  # Bright swirling surface bands (slide in counter-moving directions).
  var s = int(t * 20.0) % 12
  cw_fill_rect(x + 1 + (s % 14), 51, 6, 1, C_SAND_LIGHT)
  cw_fill_rect(x + 1 + ((s + 7) % 14), 52, 3, 1, C_SAND_SHINE)
  cw_fill_rect(x + 3 + (s % 10), 53, 5, 1, C_SAND_LIGHT)
  cw_fill_rect(x + 3 + ((10 - (s % 10)) % 10), 54, 2, 1, C_SAND_SHINE)
  cw_fill_rect(x + 6 + (s % 6), 55, 3, 1, C_SAND_LIGHT)
  # Glints sinking into the sand on both sides of the funnel.
  var sink = int(t * 9.0) % 6
  cw_fill_rect(x + 2, 53 + sink, 2, 1, C_SAND_LIGHT)
  cw_fill_rect(x + SAND_W - 4, 53 + ((sink + 3) % 6), 2, 1, C_SAND_LIGHT)
end

def draw_treasure(sx, y, t)
  var x = int(sx)
  # Cute gold sack (10x9), resting bottom row y+8 on the path.
  cw_fill_rect(x + 3, y + 0, 4, 1, C_GOLD_LIGHT)
  cw_fill_rect(x + 2, y + 1, 6, 1, C_TIE)
  cw_fill_rect(x + 1, y + 2, 8, 1, C_GOLD)
  cw_fill_rect(x + 0, y + 3, 10, 5, C_GOLD)
  cw_fill_rect(x + 0, y + 7, 10, 1, C_GOLD_DARK)
  cw_fill_rect(x + 9, y + 4, 1, 3, C_GOLD_DARK)
  cw_fill_rect(x + 2, y + 3, 2, 3, C_GOLD_LIGHT)
  cw_fill_rect(x + 5, y + 4, 1, 2, C_GOLD_LIGHT)
  # Twinkle pixels around the sack.
  var tw = int(t * 7.0) % 4
  if tw == 0
    cw_pixel(x + 1, y - 1, C_GOLD_LIGHT)
    cw_pixel(x + 8, y + 1, C_GOLD_LIGHT)
  elif tw == 1
    cw_pixel(x + 5, y - 1, C_GOLD_LIGHT)
    cw_pixel(x - 1, y + 3, C_GOLD_LIGHT)
  elif tw == 2
    cw_pixel(x + 8, y - 1, C_GOLD_LIGHT)
    cw_pixel(x + 1, y + 8, C_GOLD_LIGHT)
  else
    cw_pixel(x - 1, y + 1, C_GOLD_LIGHT)
    cw_pixel(x + 6, y + 8, C_GOLD_LIGHT)
  end
end

def draw_pickup(pe)
  # Gold sparkle burst drifting upward after grabbing the sack.
  var p = (pe - TREASURE_PICK) / 20.0
  if p < 0.0 || p >= 1.0
    return
  end
  var rise = int(p * 16.0)
  var j = 0
  while j < 5
    var sx = 15 + j * 3 + ((j * 7) % 3)
    var sy = 44 - rise - ((j * 5) % 7)
    var col = C_GOLD_LIGHT
    if j == 1 || j == 4
      col = C_TIME
    end
    if sy > 12
      cw_fill_rect(sx, sy, 1, 1, col)
      if p < 0.45
        cw_pixel(sx - 1, sy, C_GOLD)
        cw_pixel(sx + 1, sy, C_GOLD)
        cw_pixel(sx, sy - 1, C_GOLD)
      end
    end
    j = j + 1
  end
end

def draw_explorer(pe)
  var state = 0
  var p = 0.0
  if pe >= 40.0 && pe < 88.0
    state = 1   # vine swing over croc pond
    p = (pe - 40.0) / 48.0
  elif pe >= 92.0 && pe < 116.0
    state = 2   # hop over rolling log
    p = (pe - 92.0) / 24.0
  elif pe >= 126.0 && pe < 158.0
    state = 3   # big jump over quicksand
    p = (pe - 126.0) / 32.0
  end

  if state == 1
    var sn = math.sin(p * PI)
    var ex = EXPLORER_SCREEN_X + 7.0 * sn
    var top = EXPLORER_TOP - int(20.0 * sn)
    var hand_x = int(ex) + 8
    var hand_y = top + 1
    var anchor_x = hand_x + int(4.0 * math.cos(p * PI))
    if anchor_x < 2
      anchor_x = 2
    elif anchor_x > 61
      anchor_x = 61
    end
    # Hanging vine from canopy down to the raised hand.
    cw_line(anchor_x, 10, hand_x, hand_y, C_VINE)
    cw_line(anchor_x + 1, 10, hand_x, hand_y, C_LEAF_BRIGHT)
    cw_fill_rect(anchor_x - 1, 9, 3, 2, C_LEAF)
    cw_fill_rect(hand_x - 1, hand_y - 1, 3, 1, C_SKIN)
    draw_runs(EXPLORER_SWING_RLE, int(ex), top)
  elif state == 2
    var sn = math.sin(p * PI)
    var ex = EXPLORER_SCREEN_X + 3.0 * sn
    var top = EXPLORER_TOP - int(11.0 * sn)
    draw_runs(EXPLORER_JUMP_RLE, int(ex), top)
  elif state == 3
    var sn = math.sin(p * PI)
    var ex = EXPLORER_SCREEN_X + 5.0 * sn
    var top = EXPLORER_TOP - int(14.0 * sn)
    draw_runs(EXPLORER_JUMP_RLE, int(ex), top)
  else
    if int(scroll / 3.0) % 2 == 0
      draw_runs(EXPLORER_RUN_A_RLE, 14, EXPLORER_TOP)
    else
      draw_runs(EXPLORER_RUN_B_RLE, 14, EXPLORER_TOP)
    end
  end
end

def draw_bag_icon(x, y, glint)
  cw_fill_rect(x + 2, y + 0, 2, 1, C_GOLD_LIGHT)
  cw_fill_rect(x + 1, y + 1, 4, 1, C_TIE)
  cw_fill_rect(x + 1, y + 2, 4, 1, C_GOLD)
  cw_fill_rect(x + 0, y + 3, 6, 4, C_GOLD)
  cw_fill_rect(x + 0, y + 6, 6, 1, C_GOLD_DARK)
  cw_fill_rect(x + 1, y + 3, 1, 2, C_GOLD_LIGHT)
  if glint
    cw_pixel(x + 4, y + 4, C_GOLD_LIGHT)
    cw_pixel(x - 2, y + 2, C_GOLD_LIGHT)
  elif (cw_second() % 2) == 0
    cw_pixel(x + 4, y + 3, C_GOLD_LIGHT)
  end
end

# Bold 5x7 carved-stone digits (2px vertical stems, solid bars).
var JR_DIGITS = [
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

def draw_jr_digit(x, y, d, col)
  var rows = JR_DIGITS[d]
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

def draw_hud(glint)
  # Ancient carved stone plaque, top-left: bold carved HH:MM with blinking colon.
  cw_fill_rect(1, 0, 33, 10, C_PLAQUE)
  cw_fill_rect(1, 0, 33, 1, C_PLAQUE_LIGHT)
  cw_fill_rect(1, 0, 1, 10, C_PLAQUE_LIGHT)
  cw_fill_rect(1, 9, 33, 1, C_PLAQUE_DARK)
  cw_fill_rect(33, 0, 1, 10, C_PLAQUE_DARK)
  var hh = cw_hour()
  var mm = cw_minute()
  draw_jr_digit(4, 2, int(hh / 10), C_TIME)
  draw_jr_digit(10, 2, hh % 10, C_TIME)
  var colon_col = C_COLON
  if (cw_second() % 2) != 0
    colon_col = C_COLON_DIM
  end
  cw_fill_rect(16, 3, 2, 2, colon_col)
  cw_fill_rect(16, 6, 2, 2, colon_col)
  draw_jr_digit(19, 2, int(mm / 10), C_TIME)
  draw_jr_digit(25, 2, mm % 10, C_TIME)

  # Tiny gold-sack icon top-right (glints on pickup).
  cw_fill_rect(56, 1, 8, 9, C_CANOPY_DARK)
  draw_bag_icon(57, 2, glint)
end

def setup()
  last_ms = cw_millis()
  scroll = 0.0
  elapsed = 0.0
  cw_clear(C_BG_DEEP)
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
  scroll = scroll + SPEED * dt

  var phase = scroll % LOOP_W
  var pe = (phase + EXPLORER_SCREEN_X) % LOOP_W

  # --- Backdrop ---
  cw_clear(C_BG_DEEP)
  cw_fill_rect(0, 0, 64, 7, C_CANOPY_DARK)
  draw_layer(FAR_RUNS, int(scroll * 0.25) % 64)

  # Mid-ground tree trunks (slower parallax).
  var off2 = int(scroll * 0.6) % 64
  draw_trunk_wrap(16, off2)
  draw_trunk_wrap(52, off2)

  # Canopy leaves and hanging decorative vines.
  draw_layer(CANOPY_RUNS, int(scroll * 0.8) % 64)

  # --- Jungle floor ---
  cw_fill_rect(0, 50, 64, 2, C_GRASS)
  cw_fill_rect(0, 52, 64, 1, C_GRASS_DARK)
  cw_fill_rect(0, 53, 64, 6, C_DIRT)
  cw_fill_rect(0, 59, 64, 5, C_DIRT_DARK)
  draw_layer(GROUND_RUNS, int(scroll) % 64)

  # --- Hazards & treasure along the path ---
  var sx = feature_x(POND_X, phase)
  if sx > -(POND_W * 1.0) && sx < 64.0
    draw_pond(sx, elapsed)
  end

  sx = feature_x(LOG_X, phase)
  if sx > -(LOG_W * 1.0) && sx < 64.0
    draw_log(sx, elapsed)
  end

  sx = feature_x(SAND_X, phase)
  if sx > -(SAND_W * 1.0) && sx < 64.0
    draw_quicksand(sx, elapsed)
  end

  if pe < TREASURE_PICK
    sx = feature_x(TREASURE_X, phase)
    if sx > -10.0 && sx < 64.0
      draw_treasure(sx, 41, elapsed)
    end
  end

  # --- Explorer + pickup sparkles ---
  draw_explorer(pe)
  if pe >= TREASURE_PICK && pe < 198.0
    draw_pickup(pe)
  end

  # --- HUD (tiny carved time plaque + treasure icon) ---
  draw_hud(pe >= TREASURE_PICK && pe < 200.0)
end
