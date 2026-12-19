# Desert Run clockface in Berry.
#
# Retro monochrome desert runner: a 20x22 pixel T-Rex (redrawn from the
# classic pixel desert-runner silhouette) auto-runs across a scrolling
# ground line, jumping over small/medium/tall pixel cacti while clouds drift
# and a pterodactyl flaps past at head height. Every ~14s the run pauses for
# a blinking GAME OVER flash (with bumped pose) and instantly restarts.
#
# The clock is a tiny size-1 HUD score line at the top-right ("HI HH:MM"),
# with a colon that blinks once per second. All action stays above y=54 so
# the bottom notification strip remains clean.

import string

# RGB565 palette
var C_BG = 0x0841          # near-black slate
var C_FG = 0xF7BE          # warm off-white (dino, cacti, ptero, time)
var C_GND = 0xCE79         # ground line
var C_DIM = 0x7BEF         # clouds + "HI" label
var C_PEB = 0x9CF3         # ground speckles / pebbles

# Layout / physics
var GROUND_Y = 50
var DINO_X = 10
var DINO_W = 20
var DINO_H = 22
var DINO_STAND_Y = GROUND_Y - DINO_H    # 28
var SPEED = 46.0                        # scroll px/s
var JUMP_V = 75.0                       # initial jump velocity px/s
var GRAV = 180.0                        # gravity px/s^2
var CLOUD_Y1 = 12
var CLOUD_Y2 = 16
var PTERO_Y = 20
var HUD_Y = 3
var GAME_LIMIT = 14.0                   # seconds before GAME OVER flash
var GAMEOVER_DUR = 1.6

# Sprite rectangle runs: flat [x, y, w, h, ...] in sprite-local pixels.
# Dino frames are 20x22 and follow the classic pixel T-Rex silhouette:
# flat-topped blocky head with snout/mouth notch, 1px eye hole, tiny arm,
# tapered up-left tail, and alternating running legs plus a crashed pose.
var DINO_RUN_A_RLE = [
  11, 0, 8, 1, 10, 1, 10, 1, 10, 2, 2, 1, 13, 2, 7, 1, 10, 3, 10, 3, 10, 6, 5, 1,
  10, 7, 8, 1, 0, 8, 1, 2, 9, 8, 5, 1, 7, 9, 7, 1, 0, 10, 2, 1, 6, 10, 10, 1, 0,
  11, 3, 1, 5, 11, 9, 1, 15, 11, 1, 1, 0, 12, 14, 2, 1, 14, 12, 1, 2, 15, 11, 1, 3,
  16, 9, 1, 4, 17, 7, 1, 5, 18, 3, 1, 10, 18, 2, 1, 5, 19, 2, 1, 5, 20, 1, 1, 5,
  21, 2, 1,
]

var DINO_RUN_B_RLE = [
  11, 0, 8, 1, 10, 1, 10, 1, 10, 2, 2, 1, 13, 2, 7, 1, 10, 3, 10, 3, 10, 6, 5, 1,
  10, 7, 8, 1, 0, 8, 1, 2, 9, 8, 5, 1, 7, 9, 7, 1, 0, 10, 2, 1, 6, 10, 10, 1, 0,
  11, 3, 1, 5, 11, 9, 1, 15, 11, 1, 1, 0, 12, 14, 2, 1, 14, 12, 1, 2, 15, 11, 1, 3,
  16, 9, 1, 4, 17, 7, 1, 5, 18, 2, 1, 9, 18, 2, 1, 6, 19, 2, 1, 10, 19, 1, 2, 10,
  21, 2, 1,
]

var DINO_JUMP_RLE = [
  11, 0, 8, 1, 10, 1, 10, 1, 10, 2, 2, 1, 13, 2, 7, 1, 10, 3, 10, 3, 10, 6, 5, 1,
  10, 7, 8, 1, 0, 8, 1, 2, 9, 8, 5, 1, 7, 9, 7, 1, 0, 10, 2, 1, 6, 10, 10, 1, 0,
  11, 3, 1, 5, 11, 9, 1, 15, 11, 1, 1, 0, 12, 14, 2, 1, 14, 12, 1, 2, 15, 11, 1, 3,
  16, 9, 1, 4, 17, 7, 1, 5, 18, 3, 1, 9, 18, 2, 1, 5, 19, 2, 1, 10, 19, 1, 2, 5,
  20, 1, 1, 5, 21, 2, 1, 10, 21, 2, 1,
]

var DINO_CRASH_RLE = [
  11, 0, 8, 1, 10, 1, 10, 1, 10, 2, 3, 1, 14, 2, 6, 2, 10, 3, 2, 1, 10, 4, 10, 3,
  10, 7, 8, 1, 0, 8, 1, 2, 9, 8, 5, 1, 7, 9, 7, 1, 0, 10, 2, 1, 6, 10, 10, 1, 0,
  11, 3, 1, 5, 11, 9, 1, 15, 11, 1, 1, 0, 12, 14, 2, 1, 14, 12, 1, 2, 15, 11, 1, 3,
  16, 9, 1, 4, 17, 7, 1, 5, 18, 3, 1, 9, 18, 2, 1, 5, 19, 2, 1, 10, 19, 1, 2, 5,
  20, 1, 1, 5, 21, 2, 1, 10, 21, 2, 1,
]

var CACTUS_SMALL_RLE = [
  2, 0, 2, 4, 0, 2, 1, 2, 0, 4, 4, 1, 2, 5, 2, 2,
]

var CACTUS_MED_RLE = [
  2, 0, 2, 5, 0, 2, 1, 3, 5, 4, 1, 2, 0, 5, 4, 1, 2, 6, 4, 1, 2, 7, 2, 2,
]

var CACTUS_TALL_RLE = [
  3, 0, 2, 6, 1, 2, 1, 4, 6, 4, 1, 3, 1, 6, 4, 1, 3, 7, 4, 1, 3, 8, 2, 4,
]

var CLOUD_RLE = [
  5, 0, 3, 1, 10, 0, 3, 1, 3, 1, 11, 1, 1, 2, 14, 1, 0, 3, 16, 1,
]

var PTERO_UP_RLE = [
  7, 0, 2, 1, 6, 1, 4, 1, 5, 2, 6, 1, 2, 3, 2, 1, 5, 3, 7, 1, 0, 4, 14, 1,
]

var PTERO_DN_RLE = [
  2, 3, 2, 1, 5, 3, 7, 1, 0, 4, 14, 1, 5, 5, 6, 1, 6, 6, 4, 1, 7, 7, 2, 1,
]

# Ground speckles scrolling below the ground line: [x, y, w, ...] across a
# 64px repeating strip.
var PEBBLES = [
  3, 52, 1, 8, 52, 2, 17, 52, 1, 26, 52, 1, 33, 52, 3, 44, 52, 1,
  52, 52, 2, 60, 52, 1, 1, 53, 2, 13, 53, 1, 21, 53, 2, 30, 53, 1,
  38, 53, 1, 48, 53, 2, 57, 53, 1,
]

# Cactus kind table: width, height (indexed by kind 0..2).
var CACTUS_W = [4, 6, 8]
var CACTUS_H = [7, 9, 12]

# Runtime state (fresh VM per activation, reset in setup()).
var last_ms = 0
var scroll_x = 0.0
var cloud1_x = 18.0
var cloud2_x = 54.0
var cacti = []             # entries [x, kind]
var spawn_gap = 88.0       # pixels of scroll until next cactus spawn
var dino_h = 0.0           # height above ground (px)
var dino_vy = 0.0
var dino_air = false
var run_timer = 0          # ms, drives alternating leg frames
var ptero_active = true
var ptero_x = 74.0
var ptero_timer = 0.0      # seconds until next ptero
var game_time = 0.0
var gameover = false
var gameover_t = 0.0


def reset_game()
  cacti = []
  spawn_gap = 36.0
  dino_h = 0.0
  dino_vy = 0.0
  dino_air = false
  game_time = 0.0
  gameover = false
  gameover_t = 0.0
end

def tick_scene(ds)
  # Scroll ground and clouds
  scroll_x = scroll_x + SPEED * ds
  cloud1_x = cloud1_x - 5.0 * ds
  if cloud1_x < -16.0
    cloud1_x = cloud1_x + 84.0
  end
  cloud2_x = cloud2_x - 3.0 * ds
  if cloud2_x < -16.0
    cloud2_x = cloud2_x + 84.0
  end

  # Move cacti left and drop ones that left the screen
  var i = 0
  while i < size(cacti)
    cacti[i][0] = cacti[i][0] - SPEED * ds
    if cacti[i][0] < -10.0
      cacti.remove(i)
    else
      i = i + 1
    end
  end
  # Spawn a new cactus after a gap of scrolling
  spawn_gap = spawn_gap - SPEED * ds
  if spawn_gap <= 0.0
    cacti.push([66.0, cw_random(3)])
    spawn_gap = 62.0 + cw_random(70)
  end

  # Auto-jump when the next cactus approaches the dino
  if !dino_air
    var j = 0
    while j < size(cacti)
      var cx = cacti[j][0]
      if cx <= 37.0 && cx >= 18.0
        dino_air = true
        dino_vy = JUMP_V
        break
      end
      j = j + 1
    end
  end

  # Ballistic jump arc
  if dino_air
    dino_h = dino_h + dino_vy * ds
    dino_vy = dino_vy - GRAV * ds
    if dino_h <= 0.0
      dino_h = 0.0
      dino_vy = 0.0
      dino_air = false
    end
  end

  # Pterodactyl fly-by
  if ptero_active
    ptero_x = ptero_x - 26.0 * ds
    if ptero_x < -16.0
      ptero_active = false
      ptero_timer = 3.0 + cw_random(300) / 100.0
    end
  else
    ptero_timer = ptero_timer - ds
    if ptero_timer <= 0.0
      ptero_active = true
      ptero_x = 66.0
      ptero_timer = 0.0
    end
  end

  # Leg cycle while running on the ground
  if !dino_air
    run_timer = run_timer + int(ds * 1000.0 + 0.5)
    if run_timer > 100000
      run_timer = 0
    end
  end
end

def draw_scene(now)
  # Clouds
  cw_draw_rle(int(cloud1_x), CLOUD_Y1, CLOUD_RLE, C_DIM)
  cw_draw_rle(int(cloud2_x), CLOUD_Y2, CLOUD_RLE, C_DIM)

  # Pterodactyl (two wing-flap frames)
  if ptero_active
    var px = int(ptero_x)
    if px > -16 && px < 65
      if (int(now / 140)) % 2 == 0
        cw_draw_rle(px, PTERO_Y, PTERO_UP_RLE, C_FG)
      else
        cw_draw_rle(px, PTERO_Y, PTERO_DN_RLE, C_FG)
      end
    end
  end

  # Cacti
  var i = 0
  while i < size(cacti)
    var kind = cacti[i][1]
    var cx = int(cacti[i][0])
    if cx > -10 && cx < 65
      var ch = CACTUS_H[kind]
      var cy = GROUND_Y - ch
      if kind == 0
        cw_draw_rle(cx, cy, CACTUS_SMALL_RLE, C_FG)
      elif kind == 1
        cw_draw_rle(cx, cy, CACTUS_MED_RLE, C_FG)
      else
        cw_draw_rle(cx, cy, CACTUS_TALL_RLE, C_FG)
      end
    end
    i = i + 1
  end

  # Dino
  var dy = int(DINO_STAND_Y - dino_h)
  if gameover
    cw_draw_rle(DINO_X, DINO_STAND_Y, DINO_CRASH_RLE, C_FG)
  elif dino_air
    cw_draw_rle(DINO_X, dy, DINO_JUMP_RLE, C_FG)
  else
    if int(run_timer / 90) % 2 == 0
      cw_draw_rle(DINO_X, dy, DINO_RUN_A_RLE, C_FG)
    else
      cw_draw_rle(DINO_X, dy, DINO_RUN_B_RLE, C_FG)
    end
  end

  # Scrolling ground line and pebbles
  cw_fill_rect(0, GROUND_Y, 64, 1, C_GND)
  var off = int(scroll_x) % 64
  var k = 0
  while k < size(PEBBLES)
    var sx = PEBBLES[k] - off
    if sx < 0
      sx = sx + 64
    end
    cw_fill_rect(sx, PEBBLES[k + 1], PEBBLES[k + 2], 1, C_PEB)
    k = k + 3
  end
end

# Bold 5x7 pixel score digits for the monochrome dino HUD.
var DR_DIGITS = [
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

def draw_dr_digit(x, y, d, col)
  var rows = DR_DIGITS[d]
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

def draw_dr_label_char(x, y, rows, col)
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

def draw_hud(cur_hour, cur_minute, cur_second)
  # Retro monochrome score line, right aligned like the dino game's HIScore.
  draw_dr_label_char(25, 3, [5, 5, 7, 5, 5], C_DIM)   # H
  draw_dr_label_char(29, 3, [7, 2, 2, 2, 7], C_DIM)   # I
  draw_dr_digit(36, 2, int(cur_hour / 10), C_FG)
  draw_dr_digit(42, 2, cur_hour % 10, C_FG)
  if (cur_second % 2) == 0
    cw_fill_rect(48, 3, 2, 2, C_FG)
    cw_fill_rect(48, 6, 2, 2, C_FG)
  end
  draw_dr_digit(51, 2, int(cur_minute / 10), C_FG)
  draw_dr_digit(57, 2, cur_minute % 10, C_FG)
end

def draw_gameover()
  # Fast blink: ~8 Hz on/off
  if int(gameover_t * 8.0) % 2 == 0
    cw_fill_rect(4, 15, 56, 9, C_BG)
    cw_text(5, 16, "GAME OVER", C_FG, 1)
  end
end

def setup()
  last_ms = cw_millis()
  scroll_x = 0.0
  cloud1_x = 18.0
  cloud2_x = 54.0
  cacti = []
  # Place one cactus so it reaches the jump trigger shortly after start.
  cacti.push([94.0, 0])
  spawn_gap = 88.0
  dino_h = 0.0
  dino_vy = 0.0
  dino_air = false
  run_timer = 0
  ptero_active = true
  ptero_x = 74.0
  ptero_timer = 0.0
  game_time = 0.0
  gameover = false
  gameover_t = 0.0
  cw_clear(C_BG)
end

def update()
  var now = cw_millis()
  var dt_ms = now - last_ms
  if dt_ms < 0 || dt_ms > 150
    dt_ms = 32
  end
  last_ms = now
  var ds = dt_ms / 1000.0

  if !gameover
    game_time = game_time + ds
    tick_scene(ds)
    if game_time >= GAME_LIMIT && !dino_air
      gameover = true
      gameover_t = 0.0
    end
  else
    gameover_t = gameover_t + ds
    if gameover_t >= GAMEOVER_DUR
      reset_game()
    end
  end

  cw_clear(C_BG)
  draw_scene(now)
  if gameover
    draw_gameover()
  end
  draw_hud(cw_hour(), cw_minute(), cw_second())
end
