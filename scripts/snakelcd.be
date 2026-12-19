# Snake LCD clockface in Berry.
#
# Emulates a monochrome green-grey retro LCD phone screen: a slim status bar with
# signal bars, battery and a small blinking HH:MM clock, a 15x10 self-playing
# Snake game filling the screen, and a tiny soft-key / score strip at the
# bottom. The snake uses a small greedy + flood-fill AI so it keeps eating,
# growing, advancing levels and restarting after a rare game over.

import string

var GW = 15
var GH = 10
var CELL = 4
var X0 = 2
var Y0 = 11
var NC = 150

var DX = [0, 1, 0, -1]
var DY = [-1, 0, 1, 0]

var BASE_TICK = 160
var TICK_STEP = 16
var MIN_TICK = 90
var FOODS_PER_LEVEL = 5
var DEAD_MS = 1500
var LEVEL_MS = 1100

var LCD_BG
var DARK
var GRID

# State: 0 = playing, 1 = game over, 2 = level complete
var state = 0
var state_t = 0
var score = 0
var level = 1
var foods_eaten = 0
var tick_ms = BASE_TICK
var move_acc = 0
var last_ms = 0
var rng = 1

var snake = []
var occ = []
var mark = []
var gen = 1
var dir_idx = 1
var food_idx = 0


def rnd(maxv)
  rng = (rng * 1103515245 + 12345) & 0x7fffffff
  return (rng >> 8) % maxv
end

# Count free cells reachable from start_idx (which itself is occupied). The
# visited marks are stamped with gen so mark[] never needs clearing.
def reach_area(start_idx)
  gen = gen + 1
  if gen > 1000000
    gen = 1
    var z = 0
    while z < NC
      mark[z] = 0
      z = z + 1
    end
  end
  mark[start_idx] = gen
  var q = []
  q.push(start_idx)
  var head = 0
  var count = 0
  while head < size(q)
    var cur = q[head]
    head = head + 1
    var cx = cur % GW
    var cy = int(cur / GW)
    if cx > 0
      var nb = cur - 1
      if occ[nb] == 0 && mark[nb] != gen
        mark[nb] = gen
        q.push(nb)
        count = count + 1
      end
    end
    if cx < GW - 1
      var nb = cur + 1
      if occ[nb] == 0 && mark[nb] != gen
        mark[nb] = gen
        q.push(nb)
        count = count + 1
      end
    end
    if cy > 0
      var nb = cur - GW
      if occ[nb] == 0 && mark[nb] != gen
        mark[nb] = gen
        q.push(nb)
        count = count + 1
      end
    end
    if cy < GH - 1
      var nb = cur + GW
      if occ[nb] == 0 && mark[nb] != gen
        mark[nb] = gen
        q.push(nb)
        count = count + 1
      end
    end
  end
  return count
end

def choose_dir()
  var head_idx = snake[0]
  var hx = head_idx % GW
  var hy = int(head_idx / GW)
  var tail_idx = snake[size(snake) - 1]
  var fx = food_idx % GW
  var fy = int(food_idx / GW)
  var best_d = -1
  var best_score = 999999
  var rev = (dir_idx + 2) % 4
  var d = 0
  while d < 4
    if d != rev
      var nx = hx + DX[d]
      var ny = hy + DY[d]
      if nx >= 0 && nx < GW && ny >= 0 && ny < GH
        var nidx = ny * GW + nx
        var growing = (nidx == food_idx)
        var blocked = (occ[nidx] != 0)
        if blocked && !growing && nidx == tail_idx
          blocked = false
        end
        if !blocked
          if !growing
            occ[tail_idx] = 0
          end
          occ[nidx] = 1
          var area = reach_area(nidx)
          var can_reach_food = growing || (mark[food_idx] == gen)
          occ[nidx] = 0
          if !growing
            occ[tail_idx] = 1
          end

          var dx = nx - fx
          if dx < 0
            dx = -dx
          end
          var dy = ny - fy
          if dy < 0
            dy = -dy
          end
          var sc = (dx + dy) * 8
          if !can_reach_food
            sc = sc + 400
          end
          if area < size(snake) + 1
            sc = sc + 800
          end
          if area < 1
            sc = sc + 4000
          end
          if d != dir_idx
            sc = sc + 1
          end
          if sc < best_score
            best_score = sc
            best_d = d
          end
        end
      end
    end
    d = d + 1
  end
  return best_d
end

def spawn_food()
  var tries = 0
  while tries < 200
    var idx = rnd(NC)
    if occ[idx] == 0
      food_idx = idx
      return
    end
    tries = tries + 1
  end
  var i = 0
  while i < NC
    if occ[i] == 0
      food_idx = i
      return
    end
    i = i + 1
  end
  food_idx = 0
end

def reset_snake()
  var i = 0
  while i < NC
    occ[i] = 0
    i = i + 1
  end
  snake = []
  var cx = 4
  var cy = 5
  var base = cy * GW + cx
  snake.push(base + 2)
  snake.push(base + 1)
  snake.push(base)
  occ[base] = 1
  occ[base + 1] = 1
  occ[base + 2] = 1
  dir_idx = 1
  foods_eaten = 0
  spawn_food()
end

def start_new_game()
  score = 0
  level = 1
  tick_ms = BASE_TICK
  state = 0
  state_t = 0
  move_acc = 0
  reset_snake()
end

def step_snake()
  var d = choose_dir()
  if d < 0
    state = 1
    state_t = 0
    return
  end
  dir_idx = d
  var head_idx = snake[0]
  var hx = head_idx % GW
  var hy = int(head_idx / GW)
  var nidx = (hy + DY[d]) * GW + (hx + DX[d])
  var growing = (nidx == food_idx)
  if !growing
    var tail_idx = snake.pop()
    occ[tail_idx] = 0
  end
  snake.insert(0, nidx)
  occ[nidx] = 1
  if growing
    score = score + 10 * level
    if score > 999
      score = 999
    end
    foods_eaten = foods_eaten + 1
    if foods_eaten >= FOODS_PER_LEVEL
      state = 2
      state_t = 0
      food_idx = -1
    else
      spawn_food()
    end
  end
end

# Compact 5x7 LCD 7-segment digits for the status-bar clock.
var LCD_SEG_DIGITS = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]
var LCD_SEG_RECTS = [
  [1, 0, 3, 1], [4, 1, 1, 2], [4, 4, 1, 2], [1, 6, 3, 1],
  [0, 4, 1, 2], [0, 1, 1, 2], [1, 3, 3, 1]
]

def draw_lcd_digit(x, y, d, on_col, off_col)
  var mask = LCD_SEG_DIGITS[d]
  var s = 0
  while s < 7
    var r = LCD_SEG_RECTS[s]
    var col = off_col
    if (mask & (1 << s)) != 0
      col = on_col
    end
    cw_fill_rect(x + r[0], y + r[1], r[2], r[3], col)
    s = s + 1
  end
end

def draw_status(now)
  cw_frame_rect(0, 0, 64, 64, DARK)

  # signal bars (left)
  cw_fill_rect(2, 6, 2, 2, DARK)
  cw_fill_rect(5, 4, 2, 4, DARK)
  cw_fill_rect(8, 3, 2, 5, DARK)
  cw_fill_rect(11, 1, 2, 7, DARK)

  # battery (middle-left)
  cw_frame_rect(17, 2, 10, 5, DARK)
  cw_fill_rect(18, 3, 6, 3, DARK)
  cw_fill_rect(27, 3, 1, 3, DARK)

  # small LCD clock tucked into the status bar (right), with ghost segments
  var ghost = GRID
  var hh = cw_hour()
  var mm = cw_minute()
  draw_lcd_digit(33, 1, int(hh / 10), DARK, ghost)
  draw_lcd_digit(39, 1, hh % 10, DARK, ghost)
  cw_fill_rect(45, 2, 2, 2, ghost)
  cw_fill_rect(45, 5, 2, 2, ghost)
  if (now % 1000) < 500
    cw_fill_rect(45, 2, 2, 2, DARK)
    cw_fill_rect(45, 5, 2, 2, DARK)
  end
  draw_lcd_digit(48, 1, int(mm / 10), DARK, ghost)
  draw_lcd_digit(54, 1, mm % 10, DARK, ghost)
end

def draw_game()
  cw_frame_rect(1, 9, 62, 44, DARK)

  # subtle LCD pixel-grid lines
  var k = 1
  while k < GW
    cw_fill_rect(X0 + k * CELL, Y0, 1, GH * CELL, GRID)
    k = k + 1
  end
  k = 1
  while k < GH
    cw_fill_rect(X0, Y0 + k * CELL, GW * CELL, 1, GRID)
    k = k + 1
  end

  # snake segments
  var i = 0
  var n = size(snake)
  while i < n
    var idx = snake[i]
    var gx = idx % GW
    var gy = int(idx / GW)
    cw_fill_rect(X0 + gx * CELL, Y0 + gy * CELL, 3, 3, DARK)
    i = i + 1
  end

  # food dot (smaller than the snake segments)
  if food_idx >= 0
    var fx = food_idx % GW
    var fy = int(food_idx / GW)
    cw_fill_rect(X0 + fx * CELL + 1, Y0 + fy * CELL + 1, 2, 2, DARK)
  end
end

def draw_softbar()
  cw_text(2, 55, "Menu", DARK, 1)
  var s = string.format("S:%d", score)
  var w = cw_text_width(s, 1)
  cw_text(62 - w, 55, s, DARK, 1)
end

def draw_banner(msg)
  var tw = cw_text_width(msg, 1) - 1
  var bw = tw + 6
  if bw > 60
    bw = 60
  end
  var bx = int((64 - bw) / 2)
  cw_fill_rect(bx, 24, bw, 15, LCD_BG)
  cw_frame_rect(bx, 24, bw, 15, DARK)
  cw_text(bx + 3, 28, msg, DARK, 1)
end

def setup()
  LCD_BG = cw_rgb(156, 188, 20)
  DARK = cw_rgb(10, 32, 12)
  GRID = cw_rgb(136, 168, 16)

  rng = (cw_millis() & 0x7fffffff) | 1
  occ = []
  mark = []
  var i = 0
  while i < NC
    occ.push(0)
    mark.push(0)
    i = i + 1
  end
  gen = 1
  snake = []
  score = 0
  level = 1
  foods_eaten = 0
  tick_ms = BASE_TICK
  state = 0
  state_t = 0
  move_acc = 0
  last_ms = cw_millis()
  reset_snake()
  cw_clear(LCD_BG)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  if state == 0
    move_acc = move_acc + dt
    while move_acc >= tick_ms
      move_acc = move_acc - tick_ms
      step_snake()
      if state != 0
        break
      end
    end
  elif state == 1
    state_t = state_t + dt
    if state_t >= DEAD_MS
      start_new_game()
    end
  else
    state_t = state_t + dt
    if state_t >= LEVEL_MS
      level = level + 1
      tick_ms = BASE_TICK - (level - 1) * TICK_STEP
      if tick_ms < MIN_TICK
        tick_ms = MIN_TICK
      end
      state = 0
      state_t = 0
      move_acc = 0
      reset_snake()
    end
  end

  cw_clear(LCD_BG)
  draw_status(now)
  draw_game()
  draw_softbar()
  if state == 1
    draw_banner("GAME OVER")
  elif state == 2
    draw_banner(string.format("LEVEL %d", level + 1))
  end
end
