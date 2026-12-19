# Brickbreaker clockface in Berry.
#
# Retro brick-breaker built around the clock: four color-striped brick rows
# (red/orange/yellow/green), an autonomous paddle that tracks a bouncing ball,
# shatter particles and a fresh wall after each cleared board. Big HH:MM across
# the top with an amber blinking colon; a thin seconds bar separates the clock
# from the playfield. Gameplay stays in y=17..53 so the clock and the
# notification strip (y=54..63) remain clean.

import math
import string

var PI = 3.14159265

# RGB565 palette (classic arcade overlay colors on black)
var C_BLACK = 0x0000
var C_CLOCK = 0xFFFF
var C_COLON = 0xFDA5        # amber
var C_COLON_DIM = 0x6A21    # dim amber
var C_BAR = 0x8A63          # dim amber seconds bar
var C_BAR_TIP = 0xFDA5
var C_BAR_BG = 0x10C6
var C_WALL = 0x10E7
var C_BALL = 0xFFFF
var C_TRAIL = [0x44DF, 0x1A11, 0x08E9]
var C_PADDLE = 0x465F
var C_PADDLE_HI = 0xBFBF
var C_PADDLE_DK = 0x1B13
var C_CLEAR = 0xFFFF
var C_CLEAR_DIM = 0xFD45

var BRICK_COLORS = [0xF9C6, 0xFC44, 0xFEC6, 0x3689]
var BRICK_LIGHT = [0xFCB0, 0xFE6F, 0xFFD4, 0x9FD3]
var BRICK_DARK = [0x98C3, 0xAA41, 0xAC02, 0x1384]

# Layout: HUD y=2..16, playfield y=17..53, notification strip y=54..63.
var COLS = 6
var ROWS = 4
var BRICK_COUNT = 24
var BRICK_X0 = 2
var BRICK_Y0 = 18
var BRICK_W = 9
var BRICK_H = 4
var BRICK_GX = 10
var BRICK_GY = 5

var LEFT_X = 1.0
var RIGHT_X = 63.0
var TOP_Y = 17.0
var FLOOR_Y = 53.0

var PADDLE_Y = 50
var PADDLE_H = 3
var PADDLE_W = 11
var PADDLE_X_MIN = 1.0
var PADDLE_X_MAX = 52.0
var PADDLE_SPEED = 88.0

var BALL_SIZE = 2
var BALL_SPEED = 58.0
var MAX_STEP = 0.012

var last_ms = 0
var paddle_x = 0.0
var bx = 0.0
var by = 0.0
var vx = 0.0
var vy = 0.0
var ball_launched = false
var ball_wait_until = 0

var bricks = []            # 1 = alive, 0 = broken
var bricks_left = 0
var wave_clear_ms = -1

var particles = []         # [x, y, vx, vy, life, max_life, color]

var trail_x = [-10, -10, -10]
var trail_y = [-10, -10, -10]
var trail_tick = 0


def reset_wave()
  bricks = []
  var i = 0
  while i < BRICK_COUNT
    bricks.push(1)
    i = i + 1
  end
  bricks_left = BRICK_COUNT
  wave_clear_ms = -1
end

def reset_ball(delay)
  bx = paddle_x + PADDLE_W / 2.0 - BALL_SIZE / 2.0
  by = PADDLE_Y - BALL_SIZE
  var ang = (cw_random(99) - 49) * PI / 180.0
  vx = math.sin(ang) * BALL_SPEED
  vy = -math.cos(ang) * BALL_SPEED
  # Avoid a dead-vertical rally.
  if vx > -12.0 && vx < 12.0
    if vx < 0.0
      vx = -12.0
    else
      vx = 12.0
    end
    vy = -math.sqrt(BALL_SPEED * BALL_SPEED - vx * vx)
  end
  ball_launched = false
  ball_wait_until = cw_millis() + delay
  trail_x = [-10, -10, -10]
  trail_y = [-10, -10, -10]
  trail_tick = 0
end

def add_burst(cx, cy, col, count, lift)
  var i = 0
  while i < count
    var ang = cw_random(628) / 100.0
    var sp = 10.0 + cw_random(34)
    var life = 0.30 + cw_random(28) / 100.0
    var c = col
    if cw_random(4) == 0
      c = 0xFFFF
    end
    particles.push([
      cx,
      cy,
      math.cos(ang) * sp,
      math.sin(ang) * sp - lift,
      life,
      life,
      c
    ])
    i = i + 1
  end
end

def step_physics(dt)
  # Paddle AI: track the ball with a speed cap for a natural little lag.
  var target = paddle_x
  if ball_launched
    target = bx + BALL_SIZE / 2.0 - PADDLE_W / 2.0
  end
  var diff = target - paddle_x
  var move = PADDLE_SPEED * dt
  if diff > move
    paddle_x = paddle_x + move
  elif diff < -move
    paddle_x = paddle_x - move
  else
    paddle_x = target
  end
  if paddle_x < PADDLE_X_MIN
    paddle_x = PADDLE_X_MIN
  elif paddle_x > PADDLE_X_MAX
    paddle_x = PADDLE_X_MAX
  end

  if !ball_launched
    bx = paddle_x + PADDLE_W / 2.0 - BALL_SIZE / 2.0
    by = PADDLE_Y - BALL_SIZE
    return
  end

  bx = bx + vx * dt
  by = by + vy * dt

  # Side walls and ceiling under the HUD.
  if bx < LEFT_X
    bx = LEFT_X
    vx = -vx
  elif bx + BALL_SIZE > RIGHT_X
    bx = RIGHT_X - BALL_SIZE
    vx = -vx
  end
  if by < TOP_Y
    by = TOP_Y
    vy = -vy
  end

  # Paddle bounce: hit offset sets the exit angle (up to 60 degrees).
  if vy > 0.0 && by + BALL_SIZE >= PADDLE_Y && by <= PADDLE_Y + PADDLE_H
    if bx + BALL_SIZE >= paddle_x && bx <= paddle_x + PADDLE_W
      var center = bx + BALL_SIZE / 2.0
      var pcenter = paddle_x + PADDLE_W / 2.0
      var hit = (center - pcenter) / (PADDLE_W / 2.0 + 1.0)
      if hit < -1.0
        hit = -1.0
      elif hit > 1.0
        hit = 1.0
      end
      var ang = hit * (PI / 3.0)
      vx = math.sin(ang) * BALL_SPEED
      vy = -math.cos(ang) * BALL_SPEED
      if vx > -8.0 && vx < 8.0
        if vx < 0.0
          vx = -8.0
        else
          vx = 8.0
        end
        vy = -math.sqrt(BALL_SPEED * BALL_SPEED - vx * vx)
      end
      by = PADDLE_Y - BALL_SIZE
    end
  end

  # Bricks: break at most one per substep to avoid double hits.
  var i = 0
  while i < BRICK_COUNT
    if bricks[i] == 1
      var row = int(i / COLS)
      var col = i % COLS
      var rx = BRICK_X0 + col * BRICK_GX
      var ry = BRICK_Y0 + row * BRICK_GY
      if bx + BALL_SIZE > rx && bx < rx + BRICK_W && by + BALL_SIZE > ry && by < ry + BRICK_H
        var ox = rx + BRICK_W - bx
        if vx >= 0.0
          ox = bx + BALL_SIZE - rx
        end
        var oy = ry + BRICK_H - by
        if vy >= 0.0
          oy = by + BALL_SIZE - ry
        end
        if ox < oy
          if vx >= 0.0
            bx = rx - BALL_SIZE
          else
            bx = rx + BRICK_W
          end
          vx = -vx
        else
          if vy >= 0.0
            by = ry - BALL_SIZE
          else
            by = ry + BRICK_H
          end
          vy = -vy
        end
        bricks[i] = 0
        bricks_left = bricks_left - 1
        add_burst(rx + BRICK_W / 2.0, ry + BRICK_H / 2.0, BRICK_LIGHT[row], 6, 12.0)
        if bricks_left <= 0
          wave_clear_ms = cw_millis()
        end
        break
      end
    end
    i = i + 1
  end

  # Missed paddle: shatter the ball and relaunch from the paddle.
  if by > FLOOR_Y - 1.0
    add_burst(bx + 1.0, FLOOR_Y - 2.0, C_PADDLE_HI, 7, 22.0)
    reset_ball(350)
  end
end

def draw_bricks()
  var i = 0
  while i < BRICK_COUNT
    if bricks[i] == 1
      var row = int(i / COLS)
      var col = i % COLS
      var x = BRICK_X0 + col * BRICK_GX
      var y = BRICK_Y0 + row * BRICK_GY
      cw_fill_rect(x, y, BRICK_W, BRICK_H, BRICK_COLORS[row])
      cw_fill_rect(x, y, BRICK_W, 1, BRICK_LIGHT[row])
      cw_fill_rect(x, y + BRICK_H - 1, BRICK_W, 1, BRICK_DARK[row])
      cw_pixel(x + BRICK_W - 1, y + 1, BRICK_DARK[row])
      cw_pixel(x + BRICK_W - 1, y + 2, BRICK_DARK[row])
    end
    i = i + 1
  end
end

def draw_particles()
  var i = 0
  while i < size(particles)
    var p = particles[i]
    var f = p[4] / p[5]
    cw_pixel(p[0], p[1], cw_scale_color(p[6], 0.30 + 0.70 * f))
    i = i + 1
  end
end

def draw_paddle()
  var px = int(paddle_x + 0.5)
  cw_fill_rect(px + 1, PADDLE_Y, PADDLE_W - 2, 1, C_PADDLE_HI)
  cw_fill_rect(px, PADDLE_Y + 1, PADDLE_W, 1, C_PADDLE)
  cw_fill_rect(px + 1, PADDLE_Y + 2, PADDLE_W - 2, 1, C_PADDLE_DK)
end

def draw_ball()
  var i = 0
  while i < 3
    if trail_x[i] >= 0
      cw_pixel(trail_x[i], trail_y[i], C_TRAIL[i])
    end
    i = i + 1
  end
  cw_fill_rect(bx, by, BALL_SIZE, BALL_SIZE, C_BALL)
end

# Chunky arcade score digits (6x8, 2px strokes) for the top HUD.
var BB_DIGITS = [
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

def draw_bb_digit(x, y, d, col, shadow)
  var rows = BB_DIGITS[d]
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

def draw_tiny_label_char(x, y, rows, col)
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

def draw_time()
  var hh = cw_hour()
  var mm = cw_minute()
  var ss = cw_second()
  var shadow = cw_rgb(124, 46, 8)
  var label = cw_rgb(255, 168, 52)

  # Tiny "SCORE" marquee above the digits.
  draw_tiny_label_char(23, 1, [3, 4, 2, 1, 6], label)   # S
  draw_tiny_label_char(27, 1, [3, 4, 4, 4, 3], label)   # C
  draw_tiny_label_char(31, 1, [2, 5, 5, 5, 2], label)   # O
  draw_tiny_label_char(35, 1, [6, 5, 6, 5, 5], label)   # R
  draw_tiny_label_char(39, 1, [7, 4, 6, 4, 7], label)   # E

  var h1 = int(hh / 10)
  var h2 = hh % 10
  var m1 = int(mm / 10)
  var m2 = mm % 10
  draw_bb_digit(17, 7, h1, C_CLOCK, shadow)
  draw_bb_digit(24, 7, h2, C_CLOCK, shadow)
  if (ss % 2) == 0
    cw_fill_rect(31, 8, 2, 2, C_COLON)
    cw_fill_rect(31, 12, 2, 2, C_COLON)
  else
    cw_fill_rect(31, 8, 2, 2, C_COLON_DIM)
    cw_fill_rect(31, 12, 2, 2, C_COLON_DIM)
  end
  draw_bb_digit(34, 7, m1, C_CLOCK, shadow)
  draw_bb_digit(41, 7, m2, C_CLOCK, shadow)

  # Seconds progress bar between the clock and the playfield.
  cw_fill_rect(2, 16, 60, 1, C_BAR_BG)
  if ss > 0
    cw_fill_rect(2, 16, ss, 1, C_BAR)
    cw_pixel(1 + ss, 16, C_BAR_TIP)
  end
end

def setup()
  last_ms = cw_millis()
  paddle_x = (PADDLE_X_MIN + PADDLE_X_MAX) / 2.0
  particles = []
  reset_wave()
  reset_ball(600)
  cw_clear(C_BLACK)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt < 0 || dt > 250
    dt = 33
  end
  last_ms = now
  var dts = dt / 1000.0

  if !ball_launched && now >= ball_wait_until
    ball_launched = true
    bx = paddle_x + PADDLE_W / 2.0 - BALL_SIZE / 2.0
    by = PADDLE_Y - BALL_SIZE
  end

  var rem = dts
  while rem > 0.0
    var st = rem
    if st > MAX_STEP
      st = MAX_STEP
    end
    step_physics(st)
    rem = rem - st
  end

  # Dotted motion trail behind the ball.
  if ball_launched
    trail_tick = trail_tick + 1
    if trail_tick >= 2
      trail_tick = 0
      trail_x[2] = trail_x[1]
      trail_y[2] = trail_y[1]
      trail_x[1] = trail_x[0]
      trail_y[1] = trail_y[0]
      trail_x[0] = int(bx + 1.0)
      trail_y[0] = int(by + 1.0)
    end
  end

  # Particles.
  var i = 0
  while i < size(particles)
    var p = particles[i]
    p[0] = p[0] + p[2] * dts
    p[1] = p[1] + p[3] * dts
    p[3] = p[3] + 95.0 * dts
    p[4] = p[4] - dts
    if p[4] <= 0.0
      particles.remove(i)
    else
      i = i + 1
    end
  end

  # Refill the wall after a short CLEAR! pause.
  if wave_clear_ms >= 0 && now - wave_clear_ms >= 1400
    reset_wave()
    reset_ball(400)
  end

  cw_clear(C_BLACK)

  # Frame rails and floor; y=54..63 stays free for the notification strip.
  cw_fill_rect(0, 17, 1, 37, C_WALL)
  cw_fill_rect(63, 17, 1, 37, C_WALL)
  cw_fill_rect(0, 53, 64, 1, C_WALL)

  draw_bricks()

  if wave_clear_ms >= 0
    var cc = C_CLEAR
    if (int((now - wave_clear_ms) / 150) % 2) == 1
      cc = C_CLEAR_DIM
    end
    cw_text(14, 40, "CLEAR!", cc, 1)
  end

  draw_particles()
  draw_paddle()
  draw_ball()
  draw_time()
end
