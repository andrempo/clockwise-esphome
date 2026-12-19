# Plumber clockface in Berry.
# Ported from cw-cf-0x01: sky, ground, bush, hill, drifting clouds, two
# bouncing time blocks (hour/minute) and Plumber jumping once per minute.
# Draws static scenery once in setup() onto the persistent script canvas and
# only repaints dirty regions (clouds, blocks, Plumber) on update().

import string

var SKY = 0x000E
var GROUND_Y = 56
var BLOCK_Y = 8
var HOUR_X = 13
var MINUTE_X = 32
var MARIO_X = 23
var MARIO_GROUND_Y = 40
var CLOUD_Y1 = 15
var CLOUD_Y2 = 7
var CLOUD_W = 20
var CLOUD_INTERVAL1 = 1000
var CLOUD_INTERVAL2 = 2000
var BLOCK_TICK_MS = 60
var MARIO_TICK_MS = 50
var MARIO_PACE = 3
var MARIO_JUMP_HEIGHT = 14
var BLOCK_PACE = 2
var BLOCK_MAX_HEIGHT = 4

# Sprite rectangle runs generated from cw-cf-0x01/gfx/assets.h.
var BLOCK_RLE = [
  1, 0, 17, 1, 0x9A40, 0, 1, 1, 17, 0x9A40,
  1, 1, 17, 1, 0xE4E4, 18, 1, 1, 18, 0x0000,
  1, 2, 1, 16, 0xE4E4, 2, 2, 2, 2, 0x0000,
  4, 2, 11, 16, 0xE4E4, 15, 2, 2, 2, 0x0000,
  17, 2, 1, 16, 0xE4E4, 2, 4, 2, 11, 0xE4E4,
  15, 4, 2, 11, 0xE4E4, 2, 15, 2, 2, 0x0000,
  15, 15, 2, 2, 0x0000, 2, 17, 2, 1, 0xE4E4,
  15, 17, 2, 1, 0xE4E4, 1, 18, 17, 1, 0x0000,
]

var BUSH_RLE = [
  8, 0, 2, 1, 0x0000, 17, 0, 2, 1, 0x0000,
  7, 1, 1, 1, 0x0000, 8, 1, 2, 3, 0xBFE3,
  10, 1, 1, 1, 0x0000, 12, 1, 1, 1, 0x0000,
  16, 1, 1, 1, 0x0000, 17, 1, 2, 3, 0xBFE3,
  19, 1, 1, 1, 0x0000, 6, 2, 1, 2, 0x0000,
  7, 2, 1, 2, 0xBFE3, 10, 2, 1, 1, 0xBFE3,
  11, 2, 1, 1, 0x0000, 12, 2, 1, 7, 0xBFE3,
  13, 2, 1, 2, 0x0000, 15, 2, 1, 2, 0x0000,
  16, 2, 1, 2, 0xBFE3, 19, 2, 1, 1, 0xBFE3,
  20, 2, 1, 1, 0x0000, 10, 3, 1, 1, 0x0560,
  11, 3, 1, 1, 0xBFE3, 19, 3, 1, 1, 0x0560,
  20, 3, 1, 1, 0xBFE3, 5, 4, 1, 1, 0x0000,
  6, 4, 1, 1, 0xBFE3, 7, 4, 2, 1, 0x0560,
  9, 4, 2, 5, 0xBFE3, 11, 4, 1, 1, 0x0560,
  13, 4, 1, 5, 0xBFE3, 14, 4, 1, 1, 0x0000,
  15, 4, 1, 1, 0xBFE3, 16, 4, 2, 1, 0x0560,
  18, 4, 2, 5, 0xBFE3, 20, 4, 1, 1, 0x0560,
  3, 5, 2, 1, 0x0000, 5, 5, 1, 4, 0xBFE3,
  6, 5, 1, 1, 0x0560, 7, 5, 2, 4, 0xBFE3,
  11, 5, 1, 4, 0xBFE3, 14, 5, 1, 4, 0xBFE3,
  15, 5, 1, 1, 0x0560, 16, 5, 2, 4, 0xBFE3,
  20, 5, 1, 4, 0xBFE3, 2, 6, 1, 2, 0x0000,
  3, 6, 2, 3, 0xBFE3, 6, 6, 1, 3, 0xBFE3,
  15, 6, 1, 3, 0xBFE3, 1, 8, 1, 1, 0x0000,
  2, 8, 1, 1, 0xBFE3,
]

var GROUND_RLE = [
  0, 0, 1, 1, 0xE2C2, 1, 0, 3, 1, 0xF6B6,
  4, 0, 1, 5, 0x0000, 5, 0, 1, 1, 0xE2C2,
  6, 0, 1, 1, 0xF6B6, 7, 0, 1, 1, 0xE2C2,
  0, 1, 1, 2, 0xF6B6, 1, 1, 3, 3, 0xE2C2,
  5, 1, 1, 1, 0xF6B6, 6, 1, 1, 1, 0xE2C2,
  7, 1, 1, 1, 0x0000, 5, 2, 1, 1, 0xE2C2,
  6, 2, 1, 1, 0x0000, 7, 2, 1, 1, 0xE2C2,
  0, 3, 1, 1, 0x0000, 5, 3, 2, 1, 0xF6B6,
  7, 3, 1, 4, 0x0000, 0, 4, 1, 3, 0xF6B6,
  1, 4, 2, 1, 0x0000, 3, 4, 1, 1, 0xE2C2,
  5, 4, 1, 1, 0xF6B6, 6, 4, 1, 3, 0xE2C2,
  1, 5, 2, 1, 0xF6B6, 3, 5, 1, 1, 0x0000,
  4, 5, 1, 1, 0xF6B6, 5, 5, 1, 2, 0xE2C2,
  1, 6, 2, 1, 0xE2C2, 3, 6, 1, 2, 0xF6B6,
  4, 6, 1, 1, 0xE2C2, 0, 7, 1, 1, 0xE2C2,
  1, 7, 2, 1, 0x0000, 4, 7, 3, 1, 0x0000,
  7, 7, 1, 1, 0xE2C2,
]

var HILL_RLE = [
  0, 4, 2, 1, 0x0000, 0, 5, 2, 4, 0x0560,
  2, 5, 2, 1, 0x0000, 2, 6, 2, 1, 0x0560,
  4, 6, 1, 1, 0x0000, 2, 7, 1, 3, 0x0000,
  3, 7, 2, 10, 0x0560, 5, 7, 1, 1, 0x0000,
  5, 8, 1, 14, 0x0560, 6, 8, 1, 1, 0x0000,
  0, 9, 1, 2, 0x0000, 1, 9, 1, 13, 0x0560,
  6, 9, 1, 6, 0x0560, 7, 9, 1, 1, 0x0000,
  2, 10, 1, 12, 0x0560, 7, 10, 1, 12, 0x0560,
  8, 10, 1, 1, 0x0000, 0, 11, 1, 11, 0x0560,
  8, 11, 1, 11, 0x0560, 9, 11, 1, 1, 0x0000,
  9, 12, 1, 10, 0x0560, 10, 12, 1, 1, 0x0000,
  10, 13, 1, 9, 0x0560, 11, 13, 1, 1, 0x0000,
  11, 14, 1, 8, 0x0560, 12, 14, 1, 1, 0x0000,
  6, 15, 1, 3, 0x0000, 12, 15, 1, 7, 0x0560,
  13, 15, 1, 1, 0x0000, 13, 16, 1, 6, 0x0560,
  14, 16, 1, 1, 0x0000, 3, 17, 1, 5, 0x0560,
  4, 17, 1, 2, 0x0000, 14, 17, 1, 5, 0x0560,
  15, 17, 1, 1, 0x0000, 6, 18, 1, 4, 0x0560,
  15, 18, 1, 4, 0x0560, 16, 18, 1, 1, 0x0000,
  4, 19, 1, 3, 0x0560, 16, 19, 1, 3, 0x0560,
  17, 19, 1, 1, 0x0000, 17, 20, 1, 2, 0x0560,
  18, 20, 1, 1, 0x0000, 18, 21, 1, 1, 0x0560,
  19, 21, 1, 1, 0x0000,
]

var MARIO_IDLE_RLE = [
  3, 0, 6, 2, 0xF801, 2, 1, 1, 1, 0xF801,
  9, 1, 3, 1, 0xF801, 2, 2, 3, 1, 0x0000,
  5, 2, 2, 5, 0xFD28, 7, 2, 1, 2, 0x0000,
  8, 2, 2, 2, 0xFD28, 1, 3, 1, 3, 0x0000,
  2, 3, 1, 2, 0xFD28, 3, 3, 1, 2, 0x0000,
  4, 3, 1, 1, 0xFD28, 10, 3, 2, 2, 0xFD28,
  4, 4, 1, 1, 0x0000, 7, 4, 1, 1, 0xFD28,
  8, 4, 1, 2, 0x0000, 9, 4, 1, 1, 0xFD28,
  12, 4, 1, 1, 0xFD28, 2, 5, 1, 1, 0x0000,
  3, 5, 2, 2, 0xFD28, 7, 5, 1, 1, 0x0000,
  9, 5, 3, 1, 0x0000, 7, 6, 4, 1, 0xFD28,
  2, 7, 2, 3, 0x7BCF, 4, 7, 1, 3, 0xF801,
  5, 7, 4, 1, 0x7BCF, 1, 8, 1, 2, 0x7BCF,
  5, 8, 2, 1, 0x7BCF, 7, 8, 1, 2, 0xF801,
  8, 8, 4, 2, 0x7BCF, 0, 9, 1, 1, 0x7BCF,
  5, 9, 2, 4, 0xF801, 12, 9, 1, 1, 0x7BCF,
  0, 10, 2, 3, 0xFD28, 2, 10, 1, 1, 0x7BCF,
  3, 10, 1, 4, 0xF801, 4, 10, 1, 1, 0xFD28,
  7, 10, 1, 1, 0xFD28, 8, 10, 1, 4, 0xF801,
  9, 10, 1, 1, 0x7BCF, 10, 10, 3, 3, 0xFD28,
  2, 11, 1, 1, 0xFD28, 4, 11, 1, 3, 0xF801,
  7, 11, 1, 3, 0xF801, 9, 11, 1, 1, 0xFD28,
  2, 12, 1, 2, 0xF801, 9, 12, 1, 2, 0xF801,
  5, 13, 1, 1, 0xF801, 10, 13, 1, 1, 0xF801,
  1, 14, 4, 2, 0xC300, 8, 14, 4, 2, 0xC300,
  0, 15, 1, 1, 0xC300, 12, 15, 1, 1, 0xC300,
]

var MARIO_JUMP_RLE = [
  13, 0, 4, 2, 0xFD28, 6, 1, 6, 2, 0xF801,
  5, 2, 1, 1, 0xF801, 12, 2, 2, 1, 0xF801,
  14, 2, 3, 1, 0xFD28, 5, 3, 3, 1, 0x0000,
  8, 3, 2, 5, 0xFD28, 10, 3, 1, 2, 0x0000,
  11, 3, 2, 2, 0xFD28, 13, 3, 4, 2, 0x7BCF,
  4, 4, 1, 3, 0x0000, 5, 4, 1, 2, 0xFD28,
  6, 4, 1, 2, 0x0000, 7, 4, 1, 1, 0xFD28,
  7, 5, 1, 1, 0x0000, 10, 5, 1, 1, 0xFD28,
  11, 5, 1, 2, 0x0000, 12, 5, 3, 1, 0xFD28,
  15, 5, 2, 1, 0x7BCF, 5, 6, 1, 1, 0x0000,
  6, 6, 2, 2, 0xFD28, 10, 6, 1, 1, 0x0000,
  12, 6, 2, 1, 0x0000, 14, 6, 2, 1, 0x7BCF,
  10, 7, 3, 1, 0xFD28, 13, 7, 2, 1, 0x7BCF,
  2, 8, 5, 3, 0x7BCF, 7, 8, 1, 1, 0xF801,
  8, 8, 3, 1, 0x7BCF, 11, 8, 1, 1, 0xF801,
  12, 8, 2, 1, 0x7BCF, 1, 9, 1, 1, 0x7BCF,
  7, 9, 1, 2, 0x7BCF, 8, 9, 1, 7, 0xF801,
  9, 9, 3, 1, 0x7BCF, 12, 9, 2, 2, 0xF801,
  15, 9, 2, 5, 0xC300, 0, 10, 2, 2, 0xFD28,
  9, 10, 3, 1, 0xF801, 2, 11, 2, 1, 0xFD28,
  4, 11, 2, 2, 0xF801, 6, 11, 1, 1, 0x7BCF,
  7, 11, 1, 5, 0xF801, 9, 11, 1, 1, 0xFD28,
  10, 11, 2, 4, 0xF801, 12, 11, 1, 1, 0xFD28,
  13, 11, 1, 3, 0xF801, 14, 11, 1, 3, 0xC300,
  1, 12, 2, 1, 0xFD28, 3, 12, 1, 3, 0xC300,
  6, 12, 1, 4, 0xF801, 9, 12, 1, 3, 0xF801,
  12, 12, 1, 2, 0xF801, 2, 13, 1, 3, 0xC300,
  4, 13, 1, 1, 0xC300, 5, 13, 1, 3, 0xF801,
  1, 14, 1, 2, 0xC300, 4, 14, 1, 2, 0xF801,
]

var CLOUD_RLE = [
  9, 0, 3, 1, 0x0000, 7, 1, 2, 1, 0x0000,
  9, 1, 3, 3, 0xFFFF, 12, 1, 1, 1, 0x0000,
  7, 2, 2, 10, 0xFFFF, 12, 2, 2, 1, 0x049F,
  14, 2, 1, 1, 0x0000, 12, 3, 4, 1, 0xFFFF,
  6, 4, 1, 1, 0x0000, 9, 4, 1, 1, 0x049F,
  10, 4, 2, 6, 0xFFFF, 12, 4, 1, 1, 0x049F,
  13, 4, 3, 1, 0xFFFF, 4, 5, 1, 1, 0x0000,
  5, 5, 2, 5, 0xFFFF, 9, 5, 1, 6, 0xFFFF,
  12, 5, 3, 7, 0xFFFF, 15, 5, 1, 1, 0x0000,
  16, 5, 1, 8, 0xFFFF, 17, 5, 1, 1, 0x0000,
  2, 6, 1, 1, 0x0000, 3, 6, 2, 5, 0xFFFF,
  15, 6, 1, 8, 0xFFFF, 17, 6, 2, 1, 0xFFFF,
  1, 7, 1, 1, 0x0000, 2, 7, 1, 4, 0xFFFF,
  17, 7, 1, 6, 0xFFFF, 18, 7, 2, 1, 0x0000,
  0, 8, 1, 1, 0x0000, 1, 8, 1, 2, 0xFFFF,
  18, 8, 1, 6, 0xFFFF, 19, 8, 1, 1, 0x0000,
  0, 9, 1, 1, 0xFFFF, 19, 9, 1, 1, 0xFFFF,
  5, 10, 1, 1, 0xFFFF, 6, 10, 1, 2, 0x049F,
  10, 10, 1, 1, 0xFFFF, 11, 10, 1, 2, 0x049F,
  2, 11, 1, 2, 0x0000, 3, 11, 1, 2, 0xFFFF,
  4, 11, 2, 1, 0x049F, 9, 11, 2, 2, 0x049F,
  19, 11, 1, 2, 0x0000, 4, 12, 3, 1, 0xFFFF,
  7, 12, 2, 1, 0x049F, 11, 12, 1, 1, 0xFFFF,
  12, 12, 3, 1, 0x049F, 5, 13, 1, 1, 0xFFFF,
  6, 13, 1, 1, 0x0000, 7, 13, 2, 1, 0xFFFF,
  9, 13, 3, 1, 0x0000, 12, 13, 2, 1, 0xFFFF,
  14, 13, 1, 1, 0x0000, 16, 13, 1, 1, 0x0000,
  7, 14, 2, 1, 0x0000, 9, 14, 1, 1, 0xFFFF,
  12, 14, 2, 1, 0x0000,
]

# Runtime state (fresh VM per activation, reset in setup()).
var cloud1_x = 20
var cloud1_last = 0
var cloud2_x = 51
var cloud2_last = 0
var hour_y = BLOCK_Y
var hour_hit = false
var hour_dir_up = false
var hour_last = 0
var minute_y = BLOCK_Y
var minute_hit = false
var minute_dir_up = false
var minute_last = 0
var mario_y = MARIO_GROUND_Y
var mario_jumping = false
var mario_dir_up = false
var mario_jump_start_y = MARIO_GROUND_Y
var mario_last = 0
var last_jump_trigger = 0
var last_hour = -1
var last_minute = -1
var sky_dirty = true
var mario_dirty = true

def reached(now, last, interval)
  return now < last || now - last >= interval
end


def overlaps(ax, ay, aw, ah, bx, by, bw, bh)
  return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by
end

def hit_hour_block()
  if !hour_hit
    hour_hit = true
    hour_dir_up = true
  end
end

def hit_minute_block()
  if !minute_hit
    minute_hit = true
    minute_dir_up = true
  end
end

def update_hour_block(now)
  if hour_hit && reached(now, hour_last, BLOCK_TICK_MS)
    if hour_dir_up
      hour_y = hour_y - BLOCK_PACE
      if BLOCK_Y - hour_y >= BLOCK_MAX_HEIGHT
        hour_dir_up = false
      end
    else
      hour_y = hour_y + BLOCK_PACE
      if hour_y >= BLOCK_Y
        hour_y = BLOCK_Y
        hour_hit = false
      end
    end
    hour_last = now
  end
end

def update_minute_block(now)
  if minute_hit && reached(now, minute_last, BLOCK_TICK_MS)
    if minute_dir_up
      minute_y = minute_y - BLOCK_PACE
      if BLOCK_Y - minute_y >= BLOCK_MAX_HEIGHT
        minute_dir_up = false
      end
    else
      minute_y = minute_y + BLOCK_PACE
      if minute_y >= BLOCK_Y
        minute_y = BLOCK_Y
        minute_hit = false
      end
    end
    minute_last = now
  end
end

def update_clouds(now)
  if reached(now, cloud1_last, CLOUD_INTERVAL1)
    cloud1_x = cloud1_x - 1
    if cloud1_x + CLOUD_W < 0
      cloud1_x = 64
    end
    cloud1_last = now
  end
  if reached(now, cloud2_last, CLOUD_INTERVAL2)
    cloud2_x = cloud2_x - 1
    if cloud2_x + CLOUD_W < 0
      cloud2_x = 64
    end
    cloud2_last = now
  end
end

def start_mario_jump()
  mario_jumping = true
  mario_dir_up = true
  mario_jump_start_y = mario_y
end

def update_mario(now)
  if !mario_jumping || !reached(now, mario_last, MARIO_TICK_MS)
    return
  end
  if mario_dir_up
    mario_y = mario_y - MARIO_PACE
  else
    mario_y = mario_y + MARIO_PACE
  end

  # Plumber broadcasts MOVE while jumping; any overlapped block is hit and
  # broadcasts COLLISION, which makes Plumber start falling.
  var hit_hour = overlaps(MARIO_X, mario_y, 17, 16, HOUR_X, hour_y, 19, 19)
  var hit_min = overlaps(MARIO_X, mario_y, 17, 16, MINUTE_X, minute_y, 19, 19)
  if hit_hour || hit_min
    mario_dir_up = false
  end
  if hit_hour
    hit_hour_block()
  end
  if hit_min
    hit_minute_block()
  end

  if mario_jump_start_y - mario_y >= MARIO_JUMP_HEIGHT
    mario_dir_up = false
  end
  if mario_y + 16 >= GROUND_Y
    mario_y = MARIO_GROUND_Y
    mario_jumping = false
  end
  mario_last = now
end

# Chunky 6x8 block-letter digits for the two time blocks.
var PL_DIGITS = [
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

def draw_pl_digit(x, y, d, col, shadow)
  var rows = PL_DIGITS[d]
  var r = 0
  while r < 8
    var bits = rows[r]
    var c = 0
    while c < 6
      if ((bits >> (5 - c)) & 1) != 0
        var s0 = c
        while c < 6 && ((bits >> (5 - c)) & 1) != 0
          c = c + 1
        end
        cw_fill_rect(x + s0 + 1, y + r + 1, c - s0, 1, shadow)
      else
        c = c + 1
      end
    end
    c = 0
    while c < 6
      if ((bits >> (5 - c)) & 1) != 0
        var m0 = c
        while c < 6 && ((bits >> (5 - c)) & 1) != 0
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

def draw_block(x, y, text)
  cw_draw_rle(x, y, BLOCK_RLE)
  var n = size(text)
  var tw = n * 7 - 1
  var tx = x + int((19 - tw) / 2)
  var main = cw_rgb(255, 240, 196)
  var shadow = cw_rgb(66, 30, 0)
  var i = 0
  while i < n
    var d = string.byte(text[i], 0) - 48
    draw_pl_digit(tx + i * 7, y + 5, d, main, shadow)
    i = i + 1
  end
end

def draw_ground()
  var x = 0
  while x < 64
    cw_draw_rle(x, GROUND_Y, GROUND_RLE)
    x = x + 8
  end
end

def draw_sky_layer(cur_hour, cur_minute)
  cw_fill_rect(0, 0, 64, 30, SKY)
  cw_draw_rle(cloud1_x, CLOUD_Y1, CLOUD_RLE)
  cw_draw_rle(cloud2_x, CLOUD_Y2, CLOUD_RLE)
  draw_block(HOUR_X, hour_y, string.format("%d", cur_hour))
  draw_block(MINUTE_X, minute_y, string.format("%02d", cur_minute))
end

def draw_mario()
  if mario_jumping
    cw_draw_rle(MARIO_X, mario_y, MARIO_JUMP_RLE)
  else
    cw_draw_rle(MARIO_X, mario_y, MARIO_IDLE_RLE)
  end
end

def setup()
  cloud1_x = 20
  cloud1_last = 0
  cloud2_x = 51
  cloud2_last = 0
  hour_y = BLOCK_Y
  hour_hit = false
  hour_dir_up = false
  hour_last = 0
  minute_y = BLOCK_Y
  minute_hit = false
  minute_dir_up = false
  minute_last = 0
  mario_y = MARIO_GROUND_Y
  mario_jumping = false
  mario_dir_up = false
  mario_jump_start_y = MARIO_GROUND_Y
  mario_last = 0
  last_jump_trigger = 0
  last_hour = -1
  last_minute = -1
  sky_dirty = true
  mario_dirty = true

  cw_clear(SKY)
  draw_ground()
  cw_draw_rle(43, 47, BUSH_RLE)
  cw_draw_rle(0, 34, HILL_RLE)
end

def update()
  var now = cw_millis()
  var prev_cloud1_x = cloud1_x
  var prev_cloud2_x = cloud2_x
  var prev_hour_y = hour_y
  var prev_minute_y = minute_y
  var prev_mario_y = mario_y
  var prev_mario_jumping = mario_jumping

  update_clouds(now)
  update_hour_block(now)
  update_minute_block(now)
  update_mario(now)

  if cw_second() == 0 && (now < last_jump_trigger || now - last_jump_trigger > 1000)
    last_jump_trigger = now
    if !mario_jumping && (now < mario_last || now - mario_last > 500)
      start_mario_jump()
    end
  end

  var cur_hour = cw_hour()
  var cur_minute = cw_minute()

  if cloud1_x != prev_cloud1_x || cloud2_x != prev_cloud2_x || hour_y != prev_hour_y || minute_y != prev_minute_y || cur_hour != last_hour || cur_minute != last_minute
    sky_dirty = true
  end
  if mario_y != prev_mario_y || mario_jumping != prev_mario_jumping
    mario_dirty = true
  end

  if !sky_dirty && !mario_dirty
    return
  end

  if mario_dirty
    var erase_h = 16
    if prev_mario_y + erase_h > GROUND_Y
      erase_h = GROUND_Y - prev_mario_y
    end
    if erase_h > 0
      cw_fill_rect(MARIO_X, prev_mario_y, 17, erase_h, SKY)
    end
    if prev_mario_y < 30 || mario_y < 30
      sky_dirty = true
    end
  end

  if sky_dirty
    draw_sky_layer(cur_hour, cur_minute)
    last_hour = cur_hour
    last_minute = cur_minute
    sky_dirty = false
    if mario_y < 30
      mario_dirty = true
    end
  end

  if mario_dirty
    draw_mario()
    mario_dirty = false
  end
end
