# Retro handheld RPG battle clockface for Clockwise (64x64 HUB75).
# A Handheld monster-battle turn-based battle loop: LEAFY (green leaf
# creature) vs SPARK (yellow electric mouse back-sprite), HP bars that drain
# and refill, zap/leaf projectiles, hit flashes, idle bobs, and a bordered
# dialogue box with typewriter text and blinking cursor. The time is a small
# size-1 line inside the dialogue box ("TIME HH:MM") with a blinking colon.
# All sprites are original rect-run pixel art; static tables built in setup().

import string

# Muted handheld color palette (RGB565).
var INK = 0x1944
var WHITE = 0xFFDD
var PURE_WHITE = 0xFFFF
var BOX_BG = 0xF7DC
var SCENE_BG = 0xD758
var GROUND = 0x964F
var GROUND_D = 0x6D0B
var GROUND_L = 0xB712
var SHADOW = 0x5C4A
var HP_HI = 0x568B
var HP_MID = 0xF606
var HP_LOW = 0xEA88
var HP_BACK = 0x3247
var YELLOW = 0xFEC7
var YEL_L = 0xFF92
var YEL_D = 0xDC84
var LEAF = 0x5DC9
var LEAF_L = 0xA74C
var LEAF_D = 0x2B87

var CYCLE_MS = 6000

# Original sprite: LEAFY, a round green seedling creature (18x18).
# Format: x, y, w, h, color (relative to sprite origin).
var ENEMY_RLE = [
  11, 1, 4, 1, 0x2B87, 4, 2, 3, 1, 0x2B87, 10, 2, 1, 2, 0x2B87, 11, 2, 2, 1, 0xA74C, 13, 2, 2, 1, 0x5DC9, 3, 3, 3, 1, 0xA74C, 6, 3, 1, 2, 0x5DC9, 7, 3, 1, 2, 0x2B87, 8, 3, 1, 3, 0x5DC9, 9, 3, 1, 3, 0x2B87,
  11, 3, 1, 1, 0x2B87, 12, 3, 2, 1, 0x5DC9, 14, 3, 1, 1, 0x2B87, 3, 4, 3, 1, 0x5DC9, 4, 5, 3, 1, 0x2B87, 5, 6, 8, 1, 0x1944, 3, 7, 2, 1, 0x1944, 5, 7, 8, 1, 0x5DC9, 13, 7, 2, 1, 0x1944, 2, 8, 1, 2, 0x1944,
  3, 8, 1, 3, 0x5DC9, 4, 8, 1, 1, 0xFFDD, 5, 8, 1, 3, 0x1944, 6, 8, 6, 3, 0x5DC9, 12, 8, 1, 1, 0xFFDD, 13, 8, 1, 3, 0x1944, 14, 8, 1, 3, 0x5DC9, 15, 8, 1, 2, 0x1944, 4, 9, 1, 2, 0x1944, 12, 9, 1, 2, 0x1944,
  1, 10, 1, 2, 0x1944, 2, 10, 1, 1, 0x5DC9, 15, 10, 1, 1, 0x5DC9, 16, 10, 1, 2, 0x1944, 2, 11, 2, 1, 0xFBCB, 4, 11, 3, 1, 0x5DC9, 7, 11, 1, 1, 0x1944, 8, 11, 2, 1, 0x5DC9, 10, 11, 1, 1, 0x1944, 11, 11, 3, 1, 0x5DC9,
  14, 11, 2, 1, 0xFBCB, 2, 12, 1, 2, 0x1944, 3, 12, 2, 1, 0x5DC9, 5, 12, 3, 2, 0xA74C, 8, 12, 2, 1, 0x1944, 10, 12, 3, 2, 0xA74C, 13, 12, 2, 1, 0x5DC9, 15, 12, 1, 2, 0x1944, 3, 13, 1, 5, 0x1944, 4, 13, 1, 1, 0x5DC9,
  8, 13, 2, 2, 0xA74C, 13, 13, 1, 1, 0x5DC9, 14, 13, 1, 5, 0x1944, 4, 14, 1, 1, 0x1944, 5, 14, 1, 1, 0x5DC9, 6, 14, 2, 1, 0xA74C, 10, 14, 2, 1, 0xA74C, 12, 14, 1, 1, 0x5DC9, 13, 14, 1, 1, 0x1944, 4, 15, 2, 2, 0x2B87,
  6, 15, 6, 1, 0x1944, 12, 15, 2, 2, 0x2B87, 6, 16, 1, 2, 0x1944, 11, 16, 1, 2, 0x1944, 4, 17, 2, 1, 0x1944, 12, 17, 2, 1, 0x1944,
]

# Solid white silhouette of LEAFY for hit flashes (same geometry).
var ENEMY_FLASH_RLE = [
  11, 1, 4, 1, 0xFFFF, 4, 2, 3, 1, 0xFFFF, 10, 2, 1, 2, 0xFFFF, 11, 2, 2, 1, 0xFFFF, 13, 2, 2, 1, 0xFFFF, 3, 3, 3, 1, 0xFFFF, 6, 3, 1, 2, 0xFFFF, 7, 3, 1, 2, 0xFFFF, 8, 3, 1, 3, 0xFFFF, 9, 3, 1, 3, 0xFFFF,
  11, 3, 1, 1, 0xFFFF, 12, 3, 2, 1, 0xFFFF, 14, 3, 1, 1, 0xFFFF, 3, 4, 3, 1, 0xFFFF, 4, 5, 3, 1, 0xFFFF, 5, 6, 8, 1, 0xFFFF, 3, 7, 2, 1, 0xFFFF, 5, 7, 8, 1, 0xFFFF, 13, 7, 2, 1, 0xFFFF, 2, 8, 1, 2, 0xFFFF,
  3, 8, 1, 3, 0xFFFF, 4, 8, 1, 1, 0xFFFF, 5, 8, 1, 3, 0xFFFF, 6, 8, 6, 3, 0xFFFF, 12, 8, 1, 1, 0xFFFF, 13, 8, 1, 3, 0xFFFF, 14, 8, 1, 3, 0xFFFF, 15, 8, 1, 2, 0xFFFF, 4, 9, 1, 2, 0xFFFF, 12, 9, 1, 2, 0xFFFF,
  1, 10, 1, 2, 0xFFFF, 2, 10, 1, 1, 0xFFFF, 15, 10, 1, 1, 0xFFFF, 16, 10, 1, 2, 0xFFFF, 2, 11, 2, 1, 0xFFFF, 4, 11, 3, 1, 0xFFFF, 7, 11, 1, 1, 0xFFFF, 8, 11, 2, 1, 0xFFFF, 10, 11, 1, 1, 0xFFFF, 11, 11, 3, 1, 0xFFFF,
  14, 11, 2, 1, 0xFFFF, 2, 12, 1, 2, 0xFFFF, 3, 12, 2, 1, 0xFFFF, 5, 12, 3, 2, 0xFFFF, 8, 12, 2, 1, 0xFFFF, 10, 12, 3, 2, 0xFFFF, 13, 12, 2, 1, 0xFFFF, 15, 12, 1, 2, 0xFFFF, 3, 13, 1, 5, 0xFFFF, 4, 13, 1, 1, 0xFFFF,
  8, 13, 2, 2, 0xFFFF, 13, 13, 1, 1, 0xFFFF, 14, 13, 1, 5, 0xFFFF, 4, 14, 1, 1, 0xFFFF, 5, 14, 1, 1, 0xFFFF, 6, 14, 2, 1, 0xFFFF, 10, 14, 2, 1, 0xFFFF, 12, 14, 1, 1, 0xFFFF, 13, 14, 1, 1, 0xFFFF, 4, 15, 2, 2, 0xFFFF,
  6, 15, 6, 1, 0xFFFF, 12, 15, 2, 2, 0xFFFF, 6, 16, 1, 2, 0xFFFF, 11, 16, 1, 2, 0xFFFF, 4, 17, 2, 1, 0xFFFF, 12, 17, 2, 1, 0xFFFF,
]

# Original back-sprite: SPARK, yellow electric mouse with lightning tail (20x18).
var PLAYER_RLE = [
  5, 0, 2, 2, 0x1944, 15, 0, 2, 2, 0x1944, 4, 1, 1, 5, 0x1944, 14, 1, 1, 2, 0x1944, 5, 2, 2, 3, 0xFEC7, 7, 2, 1, 1, 0x1944, 15, 2, 2, 4, 0xFEC7, 17, 2, 1, 4, 0x1944, 7, 3, 1, 4, 0xFEC7, 8, 3, 1, 2, 0x1944,
  13, 3, 1, 2, 0x1944, 14, 3, 1, 4, 0xFEC7, 3, 5, 1, 1, 0x1944, 5, 5, 1, 3, 0x1944, 6, 5, 1, 2, 0xFEC7, 8, 5, 1, 2, 0xFEC7, 9, 5, 1, 3, 0x1944, 12, 5, 1, 2, 0x1944, 13, 5, 1, 1, 0xFEC7, 2, 6, 1, 1, 0x1944,
  3, 6, 2, 2, 0xFEC7, 10, 6, 2, 1, 0x1944, 13, 6, 1, 1, 0x1944, 15, 6, 1, 1, 0xFEC7, 16, 6, 1, 1, 0x1944, 1, 7, 1, 1, 0x1944, 2, 7, 1, 4, 0xFEC7, 8, 7, 1, 1, 0x1944, 10, 7, 4, 1, 0xFEC7, 14, 7, 2, 1, 0x1944,
  0, 8, 1, 2, 0x1944, 1, 8, 1, 2, 0xFEC7, 3, 8, 1, 1, 0xFEC7, 4, 8, 1, 1, 0x1944, 7, 8, 1, 1, 0x1944, 8, 8, 4, 1, 0xFF92, 12, 8, 4, 1, 0xFEC7, 16, 8, 1, 1, 0x1944, 3, 9, 1, 1, 0x1944, 6, 9, 1, 4, 0x1944,
  7, 9, 1, 3, 0xFEC7, 8, 9, 8, 1, 0x8265, 16, 9, 1, 3, 0xFEC7, 17, 9, 1, 2, 0xFBCB, 1, 10, 1, 1, 0x1944, 3, 10, 1, 2, 0xFEC7, 4, 10, 1, 1, 0x1944, 8, 10, 8, 2, 0xFEC7, 2, 11, 1, 1, 0x1944, 4, 11, 1, 2, 0xFEC7,
  5, 11, 1, 2, 0x1944, 17, 11, 1, 2, 0x1944, 3, 12, 1, 1, 0x1944, 7, 12, 10, 1, 0x8265, 4, 13, 2, 1, 0x8265, 7, 13, 1, 1, 0x1944, 8, 13, 8, 1, 0xFEC7, 16, 13, 1, 1, 0x1944, 4, 14, 1, 1, 0x1944, 5, 14, 1, 1, 0xFEC7,
  6, 14, 1, 1, 0x1944, 8, 14, 2, 1, 0x1944, 10, 14, 4, 1, 0xFEC7, 14, 14, 2, 1, 0x1944, 5, 15, 1, 3, 0x1944, 6, 15, 2, 2, 0xFEC7, 8, 15, 1, 3, 0x1944, 10, 15, 5, 1, 0x1944, 15, 15, 2, 2, 0xFEC7, 17, 15, 1, 3, 0x1944,
  14, 16, 1, 2, 0x1944, 6, 17, 2, 1, 0x1944, 15, 17, 2, 1, 0x1944,
]

var PLAYER_FLASH_RLE = [
  5, 0, 2, 2, 0xFFFF, 15, 0, 2, 2, 0xFFFF, 4, 1, 1, 5, 0xFFFF, 14, 1, 1, 2, 0xFFFF, 5, 2, 2, 3, 0xFFFF, 7, 2, 1, 1, 0xFFFF, 15, 2, 2, 4, 0xFFFF, 17, 2, 1, 4, 0xFFFF, 7, 3, 1, 4, 0xFFFF, 8, 3, 1, 2, 0xFFFF,
  13, 3, 1, 2, 0xFFFF, 14, 3, 1, 4, 0xFFFF, 3, 5, 1, 1, 0xFFFF, 5, 5, 1, 3, 0xFFFF, 6, 5, 1, 2, 0xFFFF, 8, 5, 1, 2, 0xFFFF, 9, 5, 1, 3, 0xFFFF, 12, 5, 1, 2, 0xFFFF, 13, 5, 1, 1, 0xFFFF, 2, 6, 1, 1, 0xFFFF,
  3, 6, 2, 2, 0xFFFF, 10, 6, 2, 1, 0xFFFF, 13, 6, 1, 1, 0xFFFF, 15, 6, 1, 1, 0xFFFF, 16, 6, 1, 1, 0xFFFF, 1, 7, 1, 1, 0xFFFF, 2, 7, 1, 4, 0xFFFF, 8, 7, 1, 1, 0xFFFF, 10, 7, 4, 1, 0xFFFF, 14, 7, 2, 1, 0xFFFF,
  0, 8, 1, 2, 0xFFFF, 1, 8, 1, 2, 0xFFFF, 3, 8, 1, 1, 0xFFFF, 4, 8, 1, 1, 0xFFFF, 7, 8, 1, 1, 0xFFFF, 8, 8, 4, 1, 0xFFFF, 12, 8, 4, 1, 0xFFFF, 16, 8, 1, 1, 0xFFFF, 3, 9, 1, 1, 0xFFFF, 6, 9, 1, 4, 0xFFFF,
  7, 9, 1, 3, 0xFFFF, 8, 9, 8, 1, 0xFFFF, 16, 9, 1, 3, 0xFFFF, 17, 9, 1, 2, 0xFFFF, 1, 10, 1, 1, 0xFFFF, 3, 10, 1, 2, 0xFFFF, 4, 10, 1, 1, 0xFFFF, 8, 10, 8, 2, 0xFFFF, 2, 11, 1, 1, 0xFFFF, 4, 11, 1, 2, 0xFFFF,
  5, 11, 1, 2, 0xFFFF, 17, 11, 1, 2, 0xFFFF, 3, 12, 1, 1, 0xFFFF, 7, 12, 10, 1, 0xFFFF, 4, 13, 2, 1, 0xFFFF, 7, 13, 1, 1, 0xFFFF, 8, 13, 8, 1, 0xFFFF, 16, 13, 1, 1, 0xFFFF, 4, 14, 1, 1, 0xFFFF, 5, 14, 1, 1, 0xFFFF,
  6, 14, 1, 1, 0xFFFF, 8, 14, 2, 1, 0xFFFF, 10, 14, 4, 1, 0xFFFF, 14, 14, 2, 1, 0xFFFF, 5, 15, 1, 3, 0xFFFF, 6, 15, 2, 2, 0xFFFF, 8, 15, 1, 3, 0xFFFF, 10, 15, 5, 1, 0xFFFF, 15, 15, 2, 2, 0xFFFF, 17, 15, 1, 3, 0xFFFF,
  14, 16, 1, 2, 0xFFFF, 6, 17, 2, 1, 0xFFFF, 15, 17, 2, 1, 0xFFFF,
]

# Runtime state and precomputed tables (reset/rebuilt in setup()).
var BOB = []
var TUFTS = []
var MSGS = []
var last_ms = 0
var anim_ms = 0


def draw_battle_bg()
  cw_clear(SCENE_BG)
  # Ground field with horizon line.
  cw_fill_rect(0, 21, 64, 20, GROUND)
  cw_fill_rect(0, 21, 64, 1, GROUND_D)
  # Enemy grass platform (upper right).
  cw_fill_rect(46, 15, 11, 1, GROUND_L)
  cw_fill_rect(44, 16, 15, 1, GROUND_L)
  cw_fill_rect(42, 17, 19, 1, GROUND_L)
  cw_fill_rect(41, 18, 21, 1, GROUND_L)
  cw_fill_rect(41, 19, 21, 1, GROUND_L)
  cw_fill_rect(43, 20, 17, 1, GROUND_L)
  cw_fill_rect(46, 21, 11, 1, GROUND_L)
  cw_fill_rect(46, 20, 11, 1, SHADOW)
  cw_fill_rect(47, 21, 9, 1, SHADOW)
  # Player grass platform (lower left).
  cw_fill_rect(6, 33, 15, 1, GROUND_L)
  cw_fill_rect(3, 34, 21, 1, GROUND_L)
  cw_fill_rect(1, 35, 25, 1, GROUND_L)
  cw_fill_rect(0, 36, 27, 1, GROUND_L)
  cw_fill_rect(1, 37, 25, 1, GROUND_L)
  cw_fill_rect(3, 38, 21, 1, GROUND_L)
  cw_fill_rect(6, 39, 15, 1, GROUND_L)
  cw_fill_rect(8, 38, 11, 1, SHADOW)
  cw_fill_rect(9, 39, 9, 1, SHADOW)
  # Small grass dashes.
  var i = 0
  var n = size(TUFTS)
  while i < n
    cw_fill_rect(TUFTS[i][0], TUFTS[i][1], 2, 1, GROUND_D)
    i = i + 1
  end
end

def draw_hp_bar(x, y, w, h, pct)
  cw_fill_rect(x, y, w, h, INK)
  cw_fill_rect(x + 1, y + 1, w - 2, h - 2, HP_BACK)
  var fw = int((w - 2) * pct / 100)
  if fw < 0
    fw = 0
  end
  if fw > w - 2
    fw = w - 2
  end
  if fw > 0
    var col = HP_HI
    if pct <= 55
      col = HP_MID
    end
    if pct <= 45
      col = HP_LOW
    end
    cw_fill_rect(x + 1, y + 1, fw, h - 2, col)
  end
end

def draw_enemy_box(ehp)
  cw_fill_rect(1, 1, 34, 15, INK)
  cw_fill_rect(2, 2, 32, 13, BOX_BG)
  cw_text(4, 3, "LEAFY", INK, 1)
  draw_hp_bar(3, 10, 30, 4, ehp)
end

def draw_player_box(php)
  cw_fill_rect(30, 22, 33, 15, INK)
  cw_fill_rect(31, 23, 31, 13, BOX_BG)
  cw_text(33, 24, "SPARK", INK, 1)
  draw_hp_bar(32, 31, 29, 4, php)
end

def enemy_hp(t)
  var hp = 100
  if t >= 1600 && t < 1800
    hp = 100 - int((t - 1600) * 55 / 200)
  elif t >= 1800 && t < 4100
    hp = 45
  elif t >= 4100 && t < 4900
    hp = 45 + int((t - 4100) * 55 / 800)
  end
  return hp
end

def player_hp(t)
  var hp = 100
  if t >= 3600 && t < 3800
    hp = 100 - int((t - 3600) * 60 / 200)
  elif t >= 3800 && t < 4100
    hp = 40
  elif t >= 4100 && t < 4900
    hp = 40 + int((t - 4100) * 60 / 800)
  end
  return hp
end

def draw_enemy(t, bob)
  var ex = 43
  var ey = 2 + bob
  # Enemy lunge for LEAF WHIP.
  if t >= 3000 && t < 3400
    if t < 3150
      ex = ex - int((t - 3000) * 4 / 150)
    elif t < 3300
      ex = ex - 4
    else
      ex = ex - (4 - int((t - 3300) * 4 / 100))
    end
  end
  if t >= 1600 && t < 1960
    var frame = int((t - 1600) / 70) % 2
    if frame == 0
      cw_draw_rle(ex - 1, ey, ENEMY_FLASH_RLE)
    else
      cw_draw_rle(ex + 1, ey, ENEMY_RLE)
    end
  else
    cw_draw_rle(ex, ey, ENEMY_RLE)
  end
end

def draw_player(t, bob)
  var px = 3
  var py = 20 + bob
  # Player lunge for USE ZAP.
  if t >= 1000 && t < 1450
    if t < 1150
      px = 3 + int((t - 1000) * 6 / 150)
      py = py - int((t - 1000) * 2 / 150)
    elif t < 1350
      px = 9
      py = py - 2
    else
      px = 9 - int((t - 1350) * 6 / 100)
      py = py - (2 - int((t - 1350) * 2 / 100))
    end
  end
  if t >= 3600 && t < 3960
    var frame = int((t - 3600) / 70) % 2
    if frame == 0
      cw_draw_rle(px - 1, py, PLAYER_FLASH_RLE)
    else
      cw_draw_rle(px + 1, py, PLAYER_RLE)
    end
  else
    cw_draw_rle(px, py, PLAYER_RLE)
  end
end

def draw_spark(x, y, bright)
  var c1 = YELLOW
  var c2 = PURE_WHITE
  if !bright
    c1 = PURE_WHITE
    c2 = YEL_L
  end
  cw_fill_rect(x + 2, y, 1, 5, c1)
  cw_fill_rect(x, y + 2, 5, 1, c1)
  cw_fill_rect(x + 1, y + 1, 1, 1, c1)
  cw_fill_rect(x + 3, y + 3, 1, 1, c1)
  cw_fill_rect(x + 2, y + 2, 1, 1, c2)
end

def draw_zap(pct, bright)
  # Short electric trail behind the bolt.
  if pct > 12
    var p2 = pct - 12
    cw_fill_rect(28 + int(p2 * 22 / 100), 20 - int(p2 * 7 / 100), 2, 2, YEL_D)
  end
  if pct > 24
    var p3 = pct - 24
    cw_fill_rect(28 + int(p3 * 22 / 100), 20 - int(p3 * 7 / 100), 1, 1, YELLOW)
  end
  var x = 28 + int(pct * 22 / 100)
  var y = 20 - int(pct * 7 / 100)
  draw_spark(x - 2, y - 2, bright)
end

def draw_leaf_proj(pct, spin)
  if pct > 15
    var p2 = pct - 15
    cw_fill_rect(46 - int(p2 * 30 / 100), 14 + int(p2 * 13 / 100), 1, 1, LEAF_L)
  end
  var x = 46 - int(pct * 30 / 100)
  var y = 14 + int(pct * 13 / 100)
  if spin == 0
    cw_fill_rect(x - 3, y - 1, 7, 3, LEAF_D)
    cw_fill_rect(x - 2, y, 5, 1, LEAF_L)
    cw_fill_rect(x + 2, y, 1, 1, LEAF)
  else
    cw_fill_rect(x - 1, y - 3, 3, 7, LEAF_D)
    cw_fill_rect(x, y - 2, 1, 5, LEAF_L)
    cw_fill_rect(x, y + 2, 1, 1, LEAF)
  end
end

def draw_burst(cx, cy, pct)
  var r = 1 + int(pct * 4 / 100)
  var col = YELLOW
  if int(pct / 25) % 2 == 0
    col = PURE_WHITE
  end
  cw_fill_rect(cx - r, cy, r * 2 + 1, 1, col)
  cw_fill_rect(cx, cy - r, 1, r * 2 + 1, col)
  cw_fill_rect(cx - 1, cy - 1, 3, 3, PURE_WHITE)
  cw_pixel(cx - r + 1, cy - r + 1, YELLOW)
  cw_pixel(cx + r - 1, cy - r + 1, YELLOW)
  cw_pixel(cx - r + 1, cy + r - 1, YELLOW)
  cw_pixel(cx + r - 1, cy + r - 1, YELLOW)
end

# Bold 5x7 RPG pixel digits for the dialogue-box clock line.
var PB_DIGITS = [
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

def draw_pb_digit(x, y, d, col)
  var rows = PB_DIGITS[d]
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

def draw_pb_label_char(x, y, rows, col)
  var r = 0
  while r < 5
    var bits = rows[r]
    var c = 0
    while c < 3
      if ((bits >> (2 - c)) & 1) != 0
        cw_pixel(x + c, y + r, col)
      end
      c = c + 1
    end
    r = r + 1
  end
end

def draw_pb_clock_icon(x, y, col)
  cw_fill_rect(x + 2, y, 3, 1, col)
  cw_pixel(x + 1, y + 1, col)
  cw_pixel(x + 5, y + 1, col)
  cw_pixel(x, y + 2, col)
  cw_pixel(x + 3, y + 2, col)
  cw_pixel(x + 6, y + 2, col)
  cw_pixel(x, y + 3, col)
  cw_pixel(x + 3, y + 3, col)
  cw_pixel(x + 4, y + 3, col)
  cw_pixel(x + 6, y + 3, col)
  cw_pixel(x, y + 4, col)
  cw_pixel(x + 6, y + 4, col)
  cw_pixel(x + 1, y + 5, col)
  cw_pixel(x + 5, y + 5, col)
  cw_fill_rect(x + 2, y + 6, 3, 1, col)
end

def draw_dialogue(t, phase, pt, hh, mm)
  # Bordered RPG text box across the bottom (y=40..63).
  cw_fill_rect(0, 40, 64, 24, INK)
  cw_fill_rect(1, 41, 62, 22, BOX_BG)

  # Designed clock status line: clock icon + TIME label + bold HH:MM.
  draw_pb_clock_icon(3, 43, INK)
  draw_pb_label_char(12, 44, [7, 2, 2, 2, 2], INK)   # T
  draw_pb_label_char(16, 44, [7, 2, 2, 2, 7], INK)   # I
  draw_pb_label_char(20, 44, [5, 7, 7, 5, 5], INK)   # M
  draw_pb_label_char(24, 44, [7, 4, 6, 4, 7], INK)   # E
  draw_pb_digit(29, 43, int(hh / 10), INK)
  draw_pb_digit(35, 43, hh % 10, INK)
  if int(t / 500) % 2 == 0
    cw_fill_rect(41, 44, 2, 2, INK)
    cw_fill_rect(41, 47, 2, 2, INK)
  end
  draw_pb_digit(44, 43, int(mm / 10), INK)
  draw_pb_digit(50, 43, mm % 10, INK)

  # Typewriter battle message with blinking block cursor.
  var msg = MSGS[phase]
  var mlen = size(msg)
  cw_text(3, 52, msg, INK, 1)
  var vis = 0
  if pt >= 60
    vis = int((pt - 60) / 40)
  end
  if vis > mlen
    vis = mlen
  end
  var cx = 3 + vis * 6
  cw_fill_rect(cx, 52, 63 - cx, 7, BOX_BG)
  if vis < mlen || int(t / 240) % 2 == 0
    cw_fill_rect(cx, 52, 4, 7, INK)
  end
end

def setup()
  BOB = [0, -1, -2, -1]
  TUFTS = [
    [1, 18], [24, 25], [26, 31], [24, 37], [27, 39],
    [34, 38], [42, 39], [55, 38], [61, 39], [37, 19],
  ]
  MSGS = [
    "GO SPARK!",
    "USE ZAP!",
    "SUPER HIT",
    "LEAF WHIP",
    "HEAL UP!",
    "ROUND 2!",
  ]
  last_ms = cw_millis()
  anim_ms = 0
  cw_clear(SCENE_BG)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt < 0 || dt > 200
    dt = 32
  end
  last_ms = now
  anim_ms = anim_ms + dt

  var t = anim_ms % CYCLE_MS
  var phase = int(t / 1000)
  if phase >= 6
    phase = 5
  end
  var pt = t - phase * 1000

  draw_battle_bg()

  var bob_i = int(anim_ms / 190) % 4
  var p_bob = BOB[bob_i]
  var e_bob = BOB[(bob_i + 2) % 4]

  draw_enemy_box(enemy_hp(t))
  draw_player_box(player_hp(t))
  draw_enemy(t, e_bob)
  draw_player(t, p_bob)

  # Attack effects: SPARK's zap then LEAFY's spinning leaf.
  if t >= 1200 && t < 1640
    draw_zap(int((t - 1200) * 100 / 440), int(t / 70) % 2 == 0)
  end
  if t >= 3200 && t < 3640
    draw_leaf_proj(int((t - 3200) * 100 / 440), int(t / 70) % 2)
  end
  if t >= 1600 && t < 1860
    draw_burst(51, 13, int((t - 1600) * 100 / 260))
  end
  if t >= 3600 && t < 3860
    draw_burst(14, 30, int((t - 3600) * 100 / 260))
  end

  draw_dialogue(t, phase, pt, cw_hour(), cw_minute())
end
