# Hill Runner clockface in Berry.
#
# A 64x64 HUB75 retro runner scene: vivid blue sky with drifting pixel clouds,
# green checkered hills with a brown checkerboard cliff and animated waterfall,
# blue sea horizon, scrolling brown/green checkered ground, drifting palm trees
# and sunflowers, spinning golden rings, and an original cute blue hedgehog
# runner (red shoes, swept-back quills) with fast alternating run frames. Every
# few seconds he curls into a spin-ball jump to grab a ring with a sparkle,
# bumping the ring counter.
#
# The clock is a tiny game-style HUD in the top-left/top-right corner: a small
# gold ring icon plus size-1 HH:MM (blinking colon) and an "xNN" ring counter,
# all above y=8 and well clear of the y=54..63 notification strip. The bottom
# strip is just scrolling checker ground.

import string

# --- Palette (RGB565) -------------------------------------------------------
var SKY_TOP = 0x145F
var SKY_MID = 0x3D5F
var SKY_LOW = 0x869F
var CLOUD_W = 0xFFFE       # near-white (pure white reserved for preview lock)
var CLOUD_S = 0xC73F
var SEA_LIGHT = 0x6E5F
var SEA_MID = 0x2D1F
var SEA_DARK = 0x1C1C
var HILL_LIGHT = 0x4E49
var HILL_DARK = 0x1CC7
var SOIL_LIGHT = 0xD406
var SOIL_DARK = 0x9A83
var SOIL_EDGE = 0x5942
var GRASS_LIGHT = 0x6708
var GRASS_DARK = 0x1CC5
var WATER_MID = 0x459F
var WATER_LIGHT = 0xBF9F
var WATER_DARK = 0x245D
var GOLD = 0xFE40
var GOLD_HI = 0xFFD0
var GOLD_DK = 0xC400
var HUD_SHADOW = 0x08C9
var HUD_WHITE = 0xFFFE
var HUD_TIME = 0xFFD8
var HUD_COUNT = 0xFEC8
var SONIC_B = 0x035D
var SONIC_D = 0x0193
var SONIC_T = 0xFE0F
var SONIC_W = 0xFFFE
var SONIC_K = 0x0884
var SONIC_R = 0xF000
var TRUNK_L = 0xB345
var TRUNK_D = 0x7203
var LEAF_L = 0x8749
var LEAF_D = 0x2D08
var SUN_Y = 0xFEC4
var SUN_O = 0xD302
var STEM_G = 0x24C5

# --- Layout / motion --------------------------------------------------------
var SONIC_X = 22
var SONIC_TOP_Y = 28          # 44 (ground line) - 16 (sprite height)
var TARGET_X = 27             # collectible ring above Sonic's head
var TARGET_Y = 19
var JUMP_DUR = 0.8
var JUMP_MAX = 12
var JUMP_INTERVAL = 4.0
var SPARKLE_DUR = 0.35

var CLOUD_Y = [9, 15, 12]
var RING_Y = [25, 32, 28]
var WAVE_X = [4, 20, 36, 52]
var WAVE_Y = [39, 42, 40, 41]
var WAVE_W = [6, 5, 7, 4]

# --- Precomputed rectangle-run sprites [x, y, w, h, ...] --------------------
var CLOUD_RLE = [
  7, 0, 4, 1, CLOUD_W, 5, 1, 8, 1, CLOUD_W, 3, 2, 12, 1, CLOUD_W, 2, 3, 15, 1, CLOUD_W,
  1, 4, 17, 1, CLOUD_W, 0, 5, 20, 1, CLOUD_W, 1, 6, 18, 1, CLOUD_S, 2, 7, 16, 1, CLOUD_S
]

var PALM_RLE = [
  7, 0, 2, 1, LEAF_L, 4, 1, 8, 1, LEAF_L, 2, 2, 12, 1, LEAF_L, 1, 3, 6, 1, LEAF_L,
  7, 3, 2, 4, LEAF_D, 9, 3, 6, 1, LEAF_L, 0, 4, 4, 1, LEAF_L, 4, 4, 1, 1, LEAF_D,
  11, 4, 1, 1, LEAF_D, 12, 4, 4, 1, LEAF_L, 1, 5, 3, 1, LEAF_L, 12, 5, 3, 1, LEAF_L,
  2, 6, 2, 1, LEAF_L, 12, 6, 2, 1, LEAF_L, 6, 7, 1, 4, TRUNK_D, 7, 7, 2, 4, TRUNK_L,
  9, 7, 1, 4, TRUNK_D, 5, 11, 1, 4, TRUNK_D, 6, 11, 2, 4, TRUNK_L, 8, 11, 1, 4, TRUNK_D,
  4, 15, 1, 4, TRUNK_D, 5, 15, 2, 4, TRUNK_L, 7, 15, 1, 4, TRUNK_D, 3, 19, 1, 3, TRUNK_D,
  4, 19, 2, 3, TRUNK_L, 6, 19, 1, 3, TRUNK_D
]

var SUNFLOWER_RLE = [
  3, 0, 2, 1, SUN_Y, 2, 1, 4, 1, SUN_Y, 1, 2, 2, 2, SUN_Y, 3, 2, 2, 2, SUN_O,
  5, 2, 2, 2, SUN_Y, 2, 4, 4, 1, SUN_Y, 3, 5, 2, 1, SUN_Y, 3, 6, 2, 1, STEM_G,
  1, 7, 6, 1, STEM_G, 3, 8, 2, 5, STEM_G
]

var RING_0_RLE = [
  2, 0, 4, 1, GOLD_HI, 1, 1, 1, 1, GOLD_HI, 6, 1, 1, 1, GOLD_DK, 0, 2, 1, 3, GOLD_HI,
  7, 2, 1, 4, GOLD_DK, 0, 5, 1, 1, GOLD_DK, 1, 6, 1, 1, GOLD_DK, 6, 6, 1, 1, GOLD_DK,
  2, 7, 4, 1, GOLD_DK
]

var RING_1_RLE = [
  2, 0, 4, 1, GOLD_HI, 1, 1, 1, 5, GOLD_HI, 6, 1, 1, 6, GOLD_DK, 1, 6, 1, 1, GOLD_DK,
  2, 7, 4, 1, GOLD_DK
]

var RING_2_RLE = [
  3, 0, 2, 2, GOLD_HI, 3, 2, 1, 4, GOLD_HI, 4, 2, 1, 4, GOLD_DK, 3, 6, 2, 2, GOLD_DK
]

var RING_3_RLE = [
  2, 0, 4, 1, GOLD_HI, 1, 1, 1, 5, GOLD_HI, 6, 1, 1, 6, GOLD_DK, 1, 6, 1, 1, GOLD_DK,
  2, 7, 4, 1, GOLD_DK
]

# Original blue hedgehog runner, 16x16: swept-back quills, tan muzzle/belly,
# big white eye, red shoes with white straps. Alternating legs A/B and two
# spin-ball frames for the jump.
var SONIC_RUN_A_RLE = [
  8, 0, 2, 1, SONIC_D, 7, 1, 1, 2, SONIC_D, 8, 1, 2, 1, SONIC_B, 10, 1, 1, 1, SONIC_D,
  3, 2, 2, 1, SONIC_D, 8, 2, 4, 1, SONIC_B, 12, 2, 1, 1, SONIC_D, 2, 3, 1, 1, SONIC_D,
  3, 3, 2, 1, SONIC_B, 5, 3, 2, 1, SONIC_D, 7, 3, 3, 1, SONIC_B, 10, 3, 2, 3, SONIC_W,
  12, 3, 1, 1, SONIC_B, 13, 3, 1, 1, SONIC_D, 1, 4, 1, 1, SONIC_D, 2, 4, 8, 1, SONIC_B,
  12, 4, 1, 1, SONIC_K, 13, 4, 1, 1, SONIC_B, 14, 4, 1, 4, SONIC_D, 0, 5, 2, 1, SONIC_D,
  2, 5, 3, 1, SONIC_B, 5, 5, 2, 1, SONIC_D, 7, 5, 3, 1, SONIC_B, 12, 5, 2, 1, SONIC_T,
  1, 6, 1, 1, SONIC_D, 2, 6, 2, 1, SONIC_B, 4, 6, 1, 1, SONIC_D, 6, 6, 3, 1, SONIC_B,
  9, 6, 4, 1, SONIC_T, 13, 6, 1, 1, SONIC_K, 2, 7, 2, 1, SONIC_D, 6, 7, 1, 1, SONIC_D,
  7, 7, 3, 1, SONIC_B, 10, 7, 4, 1, SONIC_T, 6, 8, 6, 1, SONIC_B, 12, 8, 1, 1, SONIC_T,
  13, 8, 1, 5, SONIC_D, 5, 9, 1, 4, SONIC_D, 6, 9, 3, 4, SONIC_B, 9, 9, 1, 1, SONIC_W,
  10, 9, 3, 1, SONIC_B, 9, 10, 3, 3, SONIC_T, 12, 10, 1, 3, SONIC_B, 4, 13, 4, 1, SONIC_R,
  10, 13, 4, 1, SONIC_R, 3, 14, 1, 1, SONIC_R, 4, 14, 2, 1, SONIC_W, 6, 14, 3, 1, SONIC_R,
  10, 14, 1, 1, SONIC_R, 11, 14, 2, 1, SONIC_W, 13, 14, 3, 1, SONIC_R, 3, 15, 6, 1, SONIC_R,
  10, 15, 6, 1, SONIC_R
]

var SONIC_RUN_B_RLE = [
  8, 0, 2, 1, SONIC_D, 7, 1, 1, 2, SONIC_D, 8, 1, 2, 1, SONIC_B, 10, 1, 1, 1, SONIC_D,
  3, 2, 2, 1, SONIC_D, 8, 2, 4, 1, SONIC_B, 12, 2, 1, 1, SONIC_D, 2, 3, 1, 1, SONIC_D,
  3, 3, 2, 1, SONIC_B, 5, 3, 2, 1, SONIC_D, 7, 3, 3, 1, SONIC_B, 10, 3, 2, 3, SONIC_W,
  12, 3, 1, 1, SONIC_B, 13, 3, 1, 1, SONIC_D, 1, 4, 1, 1, SONIC_D, 2, 4, 8, 1, SONIC_B,
  12, 4, 1, 1, SONIC_K, 13, 4, 1, 1, SONIC_B, 14, 4, 1, 4, SONIC_D, 0, 5, 2, 1, SONIC_D,
  2, 5, 3, 1, SONIC_B, 5, 5, 2, 1, SONIC_D, 7, 5, 3, 1, SONIC_B, 12, 5, 2, 1, SONIC_T,
  1, 6, 1, 1, SONIC_D, 2, 6, 2, 1, SONIC_B, 4, 6, 1, 1, SONIC_D, 6, 6, 3, 1, SONIC_B,
  9, 6, 4, 1, SONIC_T, 13, 6, 1, 1, SONIC_K, 2, 7, 2, 1, SONIC_D, 6, 7, 1, 1, SONIC_D,
  7, 7, 3, 1, SONIC_B, 10, 7, 4, 1, SONIC_T, 6, 8, 6, 1, SONIC_B, 12, 8, 1, 1, SONIC_T,
  13, 8, 1, 5, SONIC_D, 5, 9, 1, 4, SONIC_D, 6, 9, 3, 4, SONIC_B, 9, 9, 1, 1, SONIC_W,
  10, 9, 3, 1, SONIC_B, 9, 10, 3, 3, SONIC_T, 12, 10, 1, 3, SONIC_B, 4, 13, 8, 1, SONIC_R,
  3, 14, 1, 1, SONIC_R, 4, 14, 2, 1, SONIC_W, 6, 14, 4, 1, SONIC_R, 10, 14, 2, 1, SONIC_W,
  12, 14, 1, 1, SONIC_R, 2, 15, 12, 1, SONIC_R
]

var SONIC_BALL_A_RLE = [
  5, 2, 6, 1, SONIC_D, 3, 3, 2, 1, SONIC_D, 5, 3, 6, 1, SONIC_B, 11, 3, 2, 1, SONIC_D,
  2, 4, 1, 1, SONIC_D, 3, 4, 10, 1, SONIC_B, 13, 4, 1, 1, SONIC_D, 1, 5, 1, 2, SONIC_D,
  2, 5, 4, 1, SONIC_B, 6, 5, 4, 1, SONIC_W, 10, 5, 4, 1, SONIC_B, 14, 5, 1, 1, SONIC_D,
  2, 6, 3, 1, SONIC_B, 5, 6, 2, 1, SONIC_W, 7, 6, 4, 1, SONIC_B, 11, 6, 1, 1, SONIC_W,
  12, 6, 3, 1, SONIC_B, 15, 6, 1, 4, SONIC_D, 0, 7, 1, 2, SONIC_D, 1, 7, 2, 2, SONIC_B,
  3, 7, 2, 2, SONIC_W, 5, 7, 8, 2, SONIC_B, 13, 7, 1, 2, SONIC_W, 14, 7, 1, 2, SONIC_B,
  1, 9, 1, 2, SONIC_D, 2, 9, 3, 1, SONIC_B, 5, 9, 2, 1, SONIC_W, 7, 9, 4, 1, SONIC_B,
  11, 9, 1, 1, SONIC_W, 12, 9, 3, 1, SONIC_B, 2, 10, 4, 1, SONIC_B, 6, 10, 4, 1, SONIC_W,
  10, 10, 4, 1, SONIC_B, 14, 10, 1, 1, SONIC_D, 2, 11, 1, 1, SONIC_D, 3, 11, 10, 1, SONIC_B,
  13, 11, 1, 1, SONIC_D, 3, 12, 2, 1, SONIC_D, 5, 12, 6, 1, SONIC_B, 11, 12, 2, 1, SONIC_D,
  5, 13, 6, 1, SONIC_D
]

var SONIC_BALL_B_RLE = [
  5, 2, 6, 1, SONIC_D, 3, 3, 2, 1, SONIC_D, 5, 3, 6, 1, SONIC_B, 11, 3, 2, 1, SONIC_D,
  2, 4, 1, 1, SONIC_D, 3, 4, 10, 1, SONIC_B, 13, 4, 1, 1, SONIC_D, 1, 5, 1, 2, SONIC_D,
  2, 5, 5, 1, SONIC_B, 7, 5, 2, 1, SONIC_W, 9, 5, 5, 1, SONIC_B, 14, 5, 1, 2, SONIC_D,
  2, 6, 3, 1, SONIC_B, 5, 6, 2, 1, SONIC_W, 7, 6, 1, 1, SONIC_B, 8, 6, 2, 1, SONIC_W,
  10, 6, 2, 1, SONIC_B, 12, 6, 1, 1, SONIC_W, 13, 6, 1, 1, SONIC_B, 0, 7, 1, 2, SONIC_D,
  1, 7, 3, 2, SONIC_B, 4, 7, 2, 2, SONIC_W, 6, 7, 4, 2, SONIC_B, 10, 7, 2, 2, SONIC_W,
  12, 7, 3, 2, SONIC_B, 15, 7, 1, 2, SONIC_D, 1, 9, 1, 2, SONIC_D, 2, 9, 3, 1, SONIC_B,
  5, 9, 2, 1, SONIC_W, 7, 9, 1, 1, SONIC_B, 8, 9, 2, 1, SONIC_W, 10, 9, 2, 1, SONIC_B,
  12, 9, 1, 1, SONIC_W, 13, 9, 1, 1, SONIC_B, 14, 9, 1, 2, SONIC_D, 2, 10, 5, 1, SONIC_B,
  7, 10, 2, 1, SONIC_W, 9, 10, 5, 1, SONIC_B, 2, 11, 1, 1, SONIC_D, 3, 11, 10, 1, SONIC_B,
  13, 11, 1, 1, SONIC_D, 3, 12, 2, 1, SONIC_D, 5, 12, 6, 1, SONIC_B, 11, 12, 2, 1, SONIC_D,
  5, 13, 6, 1, SONIC_D
]

# Static mid-ground: green checkered hills + brown cliff checker + waterfall
# base strip. Absolute screen coords, drawn at (0, 0).
var HILLS_RLE = [
  10, 23, 6, 1, HILL_LIGHT, 16, 23, 8, 1, HILL_DARK, 24, 23, 1, 1, HILL_LIGHT,
  8, 24, 8, 5, HILL_DARK, 16, 24, 8, 5, HILL_LIGHT, 24, 24, 3, 1, HILL_DARK,
  6, 25, 2, 1, HILL_LIGHT, 24, 25, 5, 1, HILL_DARK, 4, 26, 4, 1, HILL_LIGHT,
  24, 26, 7, 1, HILL_DARK, 3, 27, 5, 1, HILL_LIGHT, 24, 27, 8, 5, HILL_DARK,
  2, 28, 6, 1, HILL_LIGHT, 32, 28, 1, 1, HILL_LIGHT, 1, 29, 3, 1, HILL_LIGHT,
  4, 29, 4, 3, SOIL_DARK, 8, 29, 4, 3, SOIL_LIGHT, 12, 29, 4, 3, SOIL_DARK,
  16, 29, 4, 15, WATER_MID, 20, 29, 4, 3, HILL_LIGHT, 32, 29, 2, 1, HILL_LIGHT,
  51, 29, 5, 1, HILL_LIGHT, 56, 29, 6, 1, HILL_DARK, 0, 30, 4, 2, HILL_LIGHT,
  32, 30, 3, 1, HILL_LIGHT, 49, 30, 7, 1, HILL_LIGHT, 56, 30, 8, 2, HILL_DARK,
  32, 31, 4, 1, HILL_LIGHT, 48, 31, 8, 1, HILL_LIGHT, 0, 32, 4, 8, HILL_DARK,
  4, 32, 4, 4, SOIL_LIGHT, 8, 32, 4, 4, SOIL_DARK, 12, 32, 4, 4, SOIL_LIGHT,
  20, 32, 4, 8, HILL_DARK, 24, 32, 8, 8, HILL_LIGHT, 32, 32, 4, 1, HILL_DARK,
  47, 32, 1, 1, HILL_LIGHT, 48, 32, 8, 8, HILL_DARK, 56, 32, 8, 8, HILL_LIGHT,
  32, 33, 5, 1, HILL_DARK, 46, 33, 2, 1, HILL_LIGHT, 32, 34, 6, 3, HILL_DARK,
  45, 34, 3, 1, HILL_LIGHT, 44, 35, 4, 2, HILL_LIGHT, 4, 36, 4, 4, SOIL_DARK,
  8, 36, 4, 4, SOIL_LIGHT, 12, 36, 4, 4, SOIL_DARK, 32, 37, 7, 3, HILL_DARK,
  43, 37, 5, 3, HILL_LIGHT, 0, 40, 4, 4, HILL_LIGHT, 4, 40, 4, 4, SOIL_LIGHT,
  8, 40, 4, 4, SOIL_DARK, 12, 40, 4, 4, SOIL_LIGHT, 20, 40, 4, 4, HILL_LIGHT,
  24, 40, 8, 4, HILL_DARK, 32, 40, 8, 4, HILL_LIGHT, 42, 40, 6, 4, HILL_DARK,
  48, 40, 8, 4, HILL_LIGHT, 56, 40, 8, 4, HILL_DARK
]

# --- Runtime state (reset in setup) -----------------------------------------
var last_ms = 0
var scroll_ground = 0.0
var scroll_cloud = 0.0
var scroll_far = 0.0
var scroll_mid = 0.0
var scroll_ring = 0.0
var scroll_water = 0.0
var wf_scroll = 0.0
var jump_active = false
var jump_elapsed = 0.0
var jump_cooldown = 1.6
var collected = false
var target_visible = true
var sparkle_time = 0.0
var ring_count = 0
var jump_height = 0
var sonic_y = 28


def draw_clouds()
  var off = int(scroll_cloud) % 96
  var i = 0
  while i < 3
    var x = (i * 36 + 8 - off) % 96
    if x < 0
      x = x + 96
    end
    x = x - 20
    if x > -20 && x < 64
      cw_draw_rle(x, CLOUD_Y[i], CLOUD_RLE)
    end
    i = i + 1
  end
end

def draw_sea_and_hills()
  cw_fill_rect(0, 36, 64, 8, SEA_MID)
  cw_fill_rect(0, 36, 64, 2, SEA_LIGHT)
  var wo = int(scroll_water) % 64
  var k = 0
  while k < 4
    var wx = (WAVE_X[k] - wo) % 64
    if wx < 0
      wx = wx + 64
    end
    cw_fill_rect(wx, WAVE_Y[k], WAVE_W[k], 1, WATER_LIGHT)
    k = k + 1
  end
  cw_draw_rle(0, 0, HILLS_RLE)
  # Animated waterfall streaks over the static blue strip (x=16..19).
  cw_fill_rect(16, 29, 4, 1, WATER_LIGHT)
  var wf = int(wf_scroll) % 15
  cw_fill_rect(17, 29 + wf, 1, 3, WATER_LIGHT)
  cw_fill_rect(18, 29 + ((wf + 8) % 15), 1, 2, CLOUD_W)
end

def draw_ground()
  cw_fill_rect(0, 44, 64, 2, GRASS_LIGHT)
  cw_fill_rect(0, 46, 64, 1, GRASS_DARK)
  cw_fill_rect(0, 47, 64, 1, SOIL_EDGE)
  var off = int(scroll_ground) % 16
  var x = -off
  var col = 0
  while x < 64
    var r = 0
    while r < 2
      var c = SOIL_LIGHT
      if ((col + r) % 2) == 1
        c = SOIL_DARK
      end
      cw_fill_rect(x, 48 + r * 8, 8, 8, c)
      r = r + 1
    end
    x = x + 8
    col = col + 1
  end
end

def draw_shadow()
  var shw = 10 - int(jump_height / 3)
  if shw < 4
    shw = 4
  end
  var shx = SONIC_X + 8 - int(shw / 2)
  cw_fill_rect(shx, 44, shw, 1, GRASS_DARK)
end

def draw_palms()
  var off = int(scroll_far) % 88
  var i = 0
  while i < 2
    var x = (i * 44 + 10 - off) % 88
    if x < 0
      x = x + 88
    end
    x = x - 16
    if x > -16 && x < 64
      cw_draw_rle(x, 22, PALM_RLE)
    end
    i = i + 1
  end
end

def draw_sunflowers()
  var off = int(scroll_mid) % 72
  var i = 0
  while i < 2
    var x = (i * 36 + 20 - off) % 72
    if x < 0
      x = x + 72
    end
    x = x - 8
    if x > -8 && x < 64
      cw_draw_rle(x, 31, SUNFLOWER_RLE)
    end
    i = i + 1
  end
end

def draw_ring_frame(x, y, sf)
  if sf == 0
    cw_draw_rle(x, y, RING_0_RLE)
  elif sf == 1
    cw_draw_rle(x, y, RING_1_RLE)
  elif sf == 2
    cw_draw_rle(x, y, RING_2_RLE)
  else
    cw_draw_rle(x, y, RING_3_RLE)
  end
end

def draw_rings(now)
  var off = int(scroll_ring) % 96
  var sf = int(now / 90) % 4
  var i = 0
  while i < 3
    var x = (i * 32 + 10 - off) % 96
    if x < 0
      x = x + 96
    end
    x = x - 8
    if x > -8 && x < 64
      draw_ring_frame(x, RING_Y[i], sf)
    end
    i = i + 1
  end
end

def draw_sonic(now)
  if jump_active
    var bf = int(jump_elapsed / 0.055) % 2
    if bf == 0
      cw_draw_rle(SONIC_X, sonic_y, SONIC_BALL_A_RLE)
    else
      cw_draw_rle(SONIC_X, sonic_y, SONIC_BALL_B_RLE)
    end
  else
    var lf = int(scroll_ground / 6.0) % 2
    if lf == 0
      cw_draw_rle(SONIC_X, sonic_y, SONIC_RUN_A_RLE)
    else
      cw_draw_rle(SONIC_X, sonic_y, SONIC_RUN_B_RLE)
    end
  end
end

def draw_sparkle()
  if sparkle_time > 0.0
    var r = 1 + int((SPARKLE_DUR - sparkle_time) * 18.0)
    if r > 5
      r = 5
    end
    cw_fill_rect(TARGET_X + 4 - r, TARGET_Y + 4, r * 2 + 1, 1, GOLD_HI)
    cw_fill_rect(TARGET_X + 4, TARGET_Y + 4 - r, 1, r * 2 + 1, HUD_WHITE)
    cw_fill_rect(TARGET_X + 4, TARGET_Y + 4, 1, 1, HUD_WHITE)
  end
end

# 16-bit italic HUD digits: 6x8, 2px strokes, top three rows sheared right.
var HUD_DIGITS = [
  [30, 51, 51, 51, 51, 51, 51, 30],   # 0
  [12, 28, 12, 12, 12, 12, 12, 30],   # 1
  [30, 51,  3,  6, 12, 24, 48, 63],   # 2
  [30, 51,  3, 14,  3,  3, 51, 30],   # 3
  [ 6, 14, 30, 54, 63,  6,  6,  6],   # 4
  [63, 48, 48, 62,  3,  3, 51, 30],   # 5
  [30, 51, 48, 62, 51, 51, 51, 30],   # 6
  [63,  3,  6,  6, 12, 12, 12, 12],   # 7
  [30, 51, 51, 30, 51, 51, 51, 30],   # 8
  [30, 51, 51, 51, 31,  3, 51, 30]    # 9
]
var HUD_X_ROWS = [17, 27, 14, 4, 14, 27, 17, 0]

def draw_hud_glyph(x, y, rows, w, col, shadow)
  var r = 0
  var h = size(rows)
  while r < h
    var bits = rows[r]
    var shift = 0
    if r < 3
      shift = 1
    end
    var c = 0
    while c < w
      if ((bits >> (w - 1 - c)) & 1) != 0
        var s0 = c
        while c < w && ((bits >> (w - 1 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + s0 + shift + 1, y + r + 1, c - s0, 1, shadow)
      else
        c = c + 1
      end
    end
    c = 0
    while c < w
      if ((bits >> (w - 1 - c)) & 1) != 0
        var m0 = c
        while c < w && ((bits >> (w - 1 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + m0 + shift, y + r, c - m0, 1, col)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def draw_hud_digit(x, y, d, col, shadow)
  draw_hud_glyph(x, y, HUD_DIGITS[d], 6, col, shadow)
end

def draw_hud(cur_hour, cur_minute, cur_second)
  # bold italic HUD time: HH:MM with gold ring icon and "xNN" counter
  cw_fill_rect(3, 1, 3, 1, GOLD_HI)
  cw_fill_rect(2, 2, 2, 1, GOLD_HI)
  cw_fill_rect(4, 2, 3, 1, GOLD)
  cw_fill_rect(1, 3, 2, 3, GOLD)
  cw_fill_rect(6, 3, 2, 3, GOLD_DK)
  cw_fill_rect(2, 6, 3, 1, GOLD)
  cw_fill_rect(5, 6, 2, 1, GOLD_DK)
  cw_fill_rect(3, 7, 3, 1, GOLD_DK)

  draw_hud_digit(9, 1, int(cur_hour / 10), HUD_TIME, HUD_SHADOW)
  draw_hud_digit(16, 1, cur_hour % 10, HUD_TIME, HUD_SHADOW)
  if (cur_second % 2) == 0
    cw_fill_rect(26, 5, 2, 2, HUD_SHADOW)
    cw_fill_rect(26, 8, 2, 2, HUD_SHADOW)
    cw_fill_rect(25, 4, 2, 2, HUD_TIME)
    cw_fill_rect(25, 7, 2, 2, HUD_TIME)
  end
  draw_hud_digit(28, 1, int(cur_minute / 10), HUD_TIME, HUD_SHADOW)
  draw_hud_digit(35, 1, cur_minute % 10, HUD_TIME, HUD_SHADOW)

  draw_hud_glyph(43, 1, HUD_X_ROWS, 5, HUD_COUNT, HUD_SHADOW)
  var cnt = ring_count % 100
  draw_hud_digit(49, 1, int(cnt / 10), HUD_COUNT, HUD_SHADOW)
  draw_hud_digit(56, 1, cnt % 10, HUD_COUNT, HUD_SHADOW)
end

def setup()
  last_ms = cw_millis()
  scroll_ground = 0.0
  scroll_cloud = 0.0
  scroll_far = 0.0
  scroll_mid = 0.0
  scroll_ring = 0.0
  scroll_water = 0.0
  wf_scroll = 0.0
  jump_active = false
  jump_elapsed = 0.0
  jump_cooldown = 1.6
  collected = false
  target_visible = true
  sparkle_time = 0.0
  ring_count = 0
  jump_height = 0
  sonic_y = SONIC_TOP_Y
  cw_clear(SKY_TOP)
end

def update()
  var now = cw_millis()
  var dt_ms = now - last_ms
  if dt_ms < 0 || dt_ms > 150
    dt_ms = 32
  end
  last_ms = now
  var ds = dt_ms / 1000.0

  scroll_ground = scroll_ground + 84.0 * ds
  scroll_cloud = scroll_cloud + 4.0 * ds
  scroll_far = scroll_far + 13.0 * ds
  scroll_mid = scroll_mid + 27.0 * ds
  scroll_ring = scroll_ring + 19.0 * ds
  scroll_water = scroll_water + 10.0 * ds
  wf_scroll = wf_scroll + 36.0 * ds

  if sparkle_time > 0.0
    sparkle_time = sparkle_time - ds
    if sparkle_time < 0.0
      sparkle_time = 0.0
    end
  end

  jump_height = 0
  if jump_active
    jump_elapsed = jump_elapsed + ds
    if !collected && jump_elapsed >= JUMP_DUR * 0.5
      collected = true
      ring_count = (ring_count + 1) % 100
      sparkle_time = SPARKLE_DUR
      target_visible = false
    end
    if jump_elapsed >= JUMP_DUR
      jump_active = false
      jump_elapsed = 0.0
      target_visible = true
      jump_cooldown = JUMP_INTERVAL
    else
      var u = jump_elapsed / JUMP_DUR
      jump_height = int(4.0 * JUMP_MAX * u * (1.0 - u) + 0.5)
      if jump_height > JUMP_MAX
        jump_height = JUMP_MAX
      end
    end
  else
    jump_cooldown = jump_cooldown - ds
    if jump_cooldown <= 0.0
      jump_active = true
      jump_elapsed = 0.0
      collected = false
      target_visible = true
      jump_cooldown = 0.0
    end
  end
  sonic_y = SONIC_TOP_Y - jump_height

  # Sky gradient
  cw_fill_rect(0, 0, 64, 18, SKY_TOP)
  cw_fill_rect(0, 18, 64, 9, SKY_MID)
  cw_fill_rect(0, 27, 64, 9, SKY_LOW)

  draw_clouds()
  draw_sea_and_hills()
  draw_ground()
  draw_shadow()
  draw_palms()
  draw_sunflowers()
  draw_rings(now)
  draw_sonic(now)
  if target_visible
    var sf = int(now / 90) % 4
    draw_ring_frame(TARGET_X, TARGET_Y, sf)
  end
  draw_sparkle()
  draw_hud(cw_hour(), cw_minute(), cw_second())
  # Single pure-white corner pixel: keeps pure white as the last GIF palette
  # entry so the host preview's delta-frame optimizer doesn't black out the
  # near-white clouds/eyes/shoes on frames after the first.
  cw_fill_rect(63, 63, 1, 1, 0xFFFF)
end
