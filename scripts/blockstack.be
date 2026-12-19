# Blockstack clockface in Berry.
#
# A self-playing 10x16 block-stacking board fills the left 40 px of the display. The
# right sidebar holds a small two-line HH / MM clock (5x7 font), a "next piece"
# preview and a tiny 3x5 score counter. Pieces are placed by a lightweight
# heuristic AI, so the board keeps clearing lines on its own. When the stack
# tops out, the board wipes clean and a new game starts automatically.

import string

var BW = 10
var BH = 16
var PITCH = 4

var FALL_START = 145     # ms per row at level 0
var FALL_STEP = 12       # faster per level
var FALL_MIN = 55
var LINES_PER_LEVEL = 8
var INPUT_MS = 25        # AI move/rotate cadence
var CLEAR_MS = 240       # line-clear flash duration
var RESET_ROW_MS = 38    # top-out wipe speed (one row at a time)

# Base coordinates (dx, dy) in a 4x4 box for I, O, T, S, Z, J, L.
var BASE_SHAPES = [
  [0, 1, 1, 1, 2, 1, 3, 1],
  [1, 0, 2, 0, 1, 1, 2, 1],
  [1, 0, 0, 1, 1, 1, 2, 1],
  [1, 0, 2, 0, 0, 1, 1, 1],
  [0, 0, 1, 0, 1, 1, 2, 1],
  [0, 0, 0, 1, 1, 1, 2, 1],
  [2, 0, 0, 1, 1, 1, 2, 1],
]

# 3x5 score digits, 3 bits per row (bit2 = left pixel).
var DIGIT_MASKS = [
  [7, 5, 5, 5, 7],
  [2, 6, 2, 2, 7],
  [7, 1, 7, 4, 7],
  [7, 1, 7, 1, 7],
  [5, 5, 7, 1, 1],
  [7, 4, 7, 1, 7],
  [7, 4, 7, 5, 7],
  [7, 1, 1, 1, 1],
  [7, 5, 7, 5, 7],
  [7, 5, 7, 1, 7],
]

var BOARD_BG
var SIDE_BG
var SEP_COL
var FRAME_COL
var BOX_BG
var CLOCK_COL
var COLON_COL
var SCORE_COL

var shapes = []
var rot_bounds = []
var pal_base = []
var pal_hi = []
var pal_lo = []
var pal_dim = []

var board = []
var bag = []
var next_type = 0
var cur_type = -1
var cur_rot = 0
var cur_x = 3
var cur_y = 0
var target_rot = 0
var target_x = 3

var state = 0           # 0 = playing, 1 = clearing lines, 2 = top-out wipe
var clear_rows = []
var clear_t = 0
var reset_row = -1
var score = 0
var lines_total = 0
var level = 0

var last_ms = 0
var fall_acc = 0.0
var input_acc = 0.0
var reset_acc = 0.0
var rng = 1


def rnd(maxv)
  rng = (rng * 1103515245 + 12345) & 0x7fffffff
  return (rng >> 8) % maxv
end

def shuffle_bag()
  bag = [0, 1, 2, 3, 4, 5, 6]
  var i = 6
  while i > 0
    var j = rnd(i + 1)
    var tmp = bag[i]
    bag[i] = bag[j]
    bag[j] = tmp
    i = i - 1
  end
end

def take_piece()
  if size(bag) == 0
    shuffle_bag()
  end
  return bag.pop()
end

def collides(shape, px, py)
  var i = 0
  while i < 4
    var cx = px + shape[i * 2]
    var cy = py + shape[i * 2 + 1]
    if cx < 0 || cx >= BW || cy >= BH
      return true
    end
    if cy >= 0 && board[cy * BW + cx] != 0
      return true
    end
    i = i + 1
  end
  return false
end

# Temporarily place a piece, score the resulting board (with full rows
# removed) and restore the board. Lower stacks, fewer holes and more cleared
# rows win; a small height penalty keeps the 16-row well from topping out.
def evaluate(shape, px, py, ptype)
  var val = ptype + 1
  var touched = 0
  var full_mask = 0
  var cleared = 0
  var i = 0
  while i < 4
    var cx = px + shape[i * 2]
    var cy = py + shape[i * 2 + 1]
    board[cy * BW + cx] = val
    if ((touched >> cy) & 1) == 0
      touched = touched | (1 << cy)
      var full = true
      var xx = 0
      while xx < BW
        if board[cy * BW + xx] == 0
          full = false
          break
        end
        xx = xx + 1
      end
      if full
        full_mask = full_mask | (1 << cy)
        cleared = cleared + 1
      end
    end
    i = i + 1
  end

  var kept_rows = BH - cleared
  var agg = 0
  var holes = 0
  var bump = 0
  var max_h = 0
  var prev_h = 0
  var x = 0
  while x < BW
    var h = 0
    var seen = false
    var pos = kept_rows
    var y = 0
    while y < BH
      if ((full_mask >> y) & 1) == 0
        if board[y * BW + x] != 0
          if !seen
            h = pos
            seen = true
          end
        elif seen
          holes = holes + 1
        end
        pos = pos - 1
      end
      y = y + 1
    end
    agg = agg + h
    if h > max_h
      max_h = h
    end
    if x > 0
      var d = h - prev_h
      if d < 0
        d = -d
      end
      bump = bump + d
    end
    prev_h = h
    x = x + 1
  end

  i = 0
  while i < 4
    var cx = px + shape[i * 2]
    var cy = py + shape[i * 2 + 1]
    board[cy * BW + cx] = 0
    i = i + 1
  end

  return 0.760666 * cleared - 0.510066 * agg - 0.35663 * holes - 0.184483 * bump - 0.3 * max_h
end

def choose_target(ptype)
  var best_score = -1000000.0
  var best_rot = 0
  var best_x = 3
  var rots = shapes[ptype]
  var r = 0
  while r < size(rots)
    var shape = rots[r]
    var b = rot_bounds[ptype][r]
    var xmin = -b[0]
    var xmax = BW - 1 - b[1]
    var px = xmin
    while px <= xmax
      if !collides(shape, px, 0)
        var py = 0
        while !collides(shape, px, py + 1)
          py = py + 1
        end
        var sc = evaluate(shape, px, py, ptype)
        if sc > best_score
          best_score = sc
          best_rot = r
          best_x = px
        end
      end
      px = px + 1
    end
    r = r + 1
  end
  target_rot = best_rot
  target_x = best_x
end

def spawn_piece()
  cur_type = next_type
  next_type = take_piece()
  cur_rot = 0
  cur_x = 3
  cur_y = 0
  if collides(shapes[cur_type][cur_rot], cur_x, cur_y)
    state = 2
    reset_row = BH - 1
    reset_acc = 0.0
    cur_type = -1
    return
  end
  choose_target(cur_type)
  input_acc = 0.0
  fall_acc = 0.0
end

def start_game()
  board = []
  var i = 0
  while i < BW * BH
    board.push(0)
    i = i + 1
  end
  state = 0
  clear_rows = []
  clear_t = 0
  reset_row = -1
  score = 0
  lines_total = 0
  level = 0
  cur_type = -1
  next_type = take_piece()
  spawn_piece()
end

def fall_interval()
  var v = FALL_START - level * FALL_STEP
  if v < FALL_MIN
    v = FALL_MIN
  end
  return v
end

def try_rotate(dir)
  var count = size(shapes[cur_type])
  var nr = (cur_rot + dir + count) % count
  var shape = shapes[cur_type][nr]
  var kicks = [0, -1, 1, -2, 2]
  var k = 0
  while k < size(kicks)
    var nx = cur_x + kicks[k]
    if !collides(shape, nx, cur_y)
      cur_rot = nr
      cur_x = nx
      return true
    end
    k = k + 1
  end
  if cur_y > 0 && !collides(shape, cur_x, cur_y - 1)
    cur_rot = nr
    cur_y = cur_y - 1
    return true
  end
  return false
end

def ai_input()
  if cur_type < 0
    return
  end
  if cur_rot != target_rot
    var count = size(shapes[cur_type])
    var diff = (target_rot - cur_rot + count) % count
    var dir = 1
    if diff * 2 > count
      dir = -1
    end
    try_rotate(dir)
  elif cur_x < target_x
    if !collides(shapes[cur_type][cur_rot], cur_x + 1, cur_y)
      cur_x = cur_x + 1
    end
  elif cur_x > target_x
    if !collides(shapes[cur_type][cur_rot], cur_x - 1, cur_y)
      cur_x = cur_x - 1
    end
  end
end

def collapse_rows(rows)
  var nb = []
  var removed = size(rows)
  var i = 0
  while i < removed * BW
    nb.push(0)
    i = i + 1
  end
  var y = 0
  while y < BH
    var full = false
    var k = 0
    while k < removed
      if rows[k] == y
        full = true
        break
      end
      k = k + 1
    end
    if !full
      var x = 0
      while x < BW
        nb.push(board[y * BW + x])
        x = x + 1
      end
    end
    y = y + 1
  end
  board = nb
end

def lock_piece()
  var shape = shapes[cur_type][cur_rot]
  var val = cur_type + 1
  var i = 0
  while i < 4
    var cx = cur_x + shape[i * 2]
    var cy = cur_y + shape[i * 2 + 1]
    if cy >= 0
      board[cy * BW + cx] = val
    end
    i = i + 1
  end

  var rows = []
  var y = 0
  while y < BH
    var full = true
    var x = 0
    while x < BW
      if board[y * BW + x] == 0
        full = false
        break
      end
      x = x + 1
    end
    if full
      rows.push(y)
    end
    y = y + 1
  end

  if size(rows) > 0
    clear_rows = rows
    clear_t = 0
    state = 1
    cur_type = -1
  else
    spawn_piece()
  end
end

def step_down()
  var shape = shapes[cur_type][cur_rot]
  if !collides(shape, cur_x, cur_y + 1)
    cur_y = cur_y + 1
  else
    lock_piece()
  end
end

def update_play(dt)
  input_acc = input_acc + dt
  while input_acc >= INPUT_MS
    input_acc = input_acc - INPUT_MS
    ai_input()
  end
  fall_acc = fall_acc + dt
  var interval = fall_interval()
  while fall_acc >= interval
    fall_acc = fall_acc - interval
    if state == 0 && cur_type >= 0
      step_down()
    end
  end
end

def draw_block_px(x, y, t)
  cw_fill_rect(x, y, 3, 3, pal_base[t])
  cw_fill_rect(x, y, 3, 1, pal_hi[t])
  cw_fill_rect(x, y + 2, 3, 1, pal_lo[t])
end

def draw_board()
  cw_fill_rect(0, 0, BW * PITCH, BH * PITCH, BOARD_BG)

  var y = 0
  while y < BH
    var flash_row = false
    if state == 1
      var k = 0
      while k < size(clear_rows)
        if clear_rows[k] == y
          flash_row = true
          break
        end
        k = k + 1
      end
    end
    var x = 0
    while x < BW
      var v = board[y * BW + x]
      if v != 0
        if flash_row && (int(clear_t / 55) % 2) == 0
          cw_fill_rect(x * PITCH, y * PITCH, 3, 3, 0xFFFF)
        else
          draw_block_px(x * PITCH, y * PITCH, v - 1)
        end
      end
      x = x + 1
    end
    y = y + 1
  end

  if state == 0 && cur_type >= 0
    var shape = shapes[cur_type][cur_rot]
    var gy = cur_y
    while !collides(shape, cur_x, gy + 1)
      gy = gy + 1
    end
    if gy != cur_y
      var i = 0
      while i < 4
        var gx = cur_x + shape[i * 2]
        var gyy = gy + shape[i * 2 + 1]
        cw_fill_rect(gx * PITCH, gyy * PITCH, 3, 3, pal_dim[cur_type])
        i = i + 1
      end
    end
    i = 0
    while i < 4
      var cx = cur_x + shape[i * 2]
      var cy = cur_y + shape[i * 2 + 1]
      if cy >= 0
        draw_block_px(cx * PITCH, cy * PITCH, cur_type)
      end
      i = i + 1
    end
  elif state == 2 && reset_row >= 0
    var x = 0
    while x < BW
      cw_fill_rect(x * PITCH, reset_row * PITCH, 3, 3, cw_rgb(205, 232, 255))
      x = x + 1
    end
  end
end

def draw_preview(t)
  if t < 0
    return
  end
  cw_fill_rect(42, 23, 22, 22, BOX_BG)
  cw_frame_rect(42, 23, 22, 22, FRAME_COL)

  var shape = shapes[t][0]
  var b = rot_bounds[t][0]
  var minx = b[0]
  var miny = b[2]
  var w = (b[1] - minx + 1) * PITCH - 1
  var h = (b[3] - miny + 1) * PITCH - 1
  var ox = 43 + int((20 - w) / 2)
  var oy = 24 + int((20 - h) / 2)
  var i = 0
  while i < 4
    var dx = shape[i * 2] - minx
    var dy = shape[i * 2 + 1] - miny
    draw_block_px(ox + dx * PITCH, oy + dy * PITCH, t)
    i = i + 1
  end
end

def draw_tiny_digit(x, y, d, col)
  var mask = DIGIT_MASKS[d]
  var row = 0
  while row < 5
    var m = mask[row]
    if m == 7
      cw_fill_rect(x, y + row, 3, 1, col)
    elif m == 5
      cw_pixel(x, y + row, col)
      cw_pixel(x + 2, y + row, col)
    elif m == 6
      cw_fill_rect(x, y + row, 2, 1, col)
    elif m == 2
      cw_pixel(x + 1, y + row, col)
    elif m == 4
      cw_pixel(x, y + row, col)
    elif m == 1
      cw_pixel(x + 2, y + row, col)
    end
    row = row + 1
  end
end

def draw_score()
  var s = score
  if s > 99999
    s = 99999
  end
  var div = 10000
  var x = 43
  while div >= 1
    var d = (s / div) % 10
    draw_tiny_digit(x, 48, d, SCORE_COL)
    x = x + 4
    div = div / 10
  end
end

# Bold 6x8 Tetris-style clock digits (2px strokes).
var BS_DIGITS = [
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

def draw_bs_digit(x, y, d, col, shadow)
  var rows = BS_DIGITS[d]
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

def draw_sidebar(now)
  cw_fill_rect(41, 0, 23, 64, SIDE_BG)
  cw_fill_rect(40, 0, 1, 64, SEP_COL)

  var shadow = cw_rgb(24, 64, 128)
  var hh = cw_hour()
  var mm = cw_minute()
  draw_bs_digit(46, 0, int(hh / 10), CLOCK_COL, shadow)
  draw_bs_digit(53, 0, hh % 10, CLOCK_COL, shadow)
  var colon_col = cw_rgb(78, 58, 18)
  if (now % 1000) < 500
    colon_col = COLON_COL
  end
  cw_fill_rect(52, 9, 2, 1, colon_col)
  cw_fill_rect(52, 11, 2, 1, colon_col)
  draw_bs_digit(46, 12, int(mm / 10), CLOCK_COL, shadow)
  draw_bs_digit(53, 12, mm % 10, CLOCK_COL, shadow)

  cw_fill_rect(45, 21, 16, 1, SEP_COL)
  draw_preview(next_type)
  draw_score()
end

def setup()
  rng = (cw_millis() & 0x7fffffff) | 1

  BOARD_BG = cw_rgb(4, 6, 16)
  SIDE_BG = cw_rgb(2, 3, 8)
  SEP_COL = cw_rgb(24, 34, 64)
  FRAME_COL = cw_rgb(42, 66, 118)
  BOX_BG = cw_rgb(5, 7, 16)
  CLOCK_COL = cw_rgb(190, 235, 255)
  COLON_COL = cw_rgb(255, 190, 50)
  SCORE_COL = cw_rgb(255, 200, 60)

  pal_base = []
  pal_hi = []
  pal_lo = []
  pal_dim = []
  # I, O, T, S, Z, J, L
  pal_base.push(cw_rgb(0, 220, 235))
  pal_base.push(cw_rgb(245, 210, 0))
  pal_base.push(cw_rgb(165, 55, 240))
  pal_base.push(cw_rgb(40, 220, 80))
  pal_base.push(cw_rgb(240, 45, 60))
  pal_base.push(cw_rgb(45, 95, 250))
  pal_base.push(cw_rgb(250, 140, 25))

  pal_hi.push(cw_rgb(145, 255, 255))
  pal_hi.push(cw_rgb(255, 246, 145))
  pal_hi.push(cw_rgb(222, 155, 255))
  pal_hi.push(cw_rgb(155, 255, 175))
  pal_hi.push(cw_rgb(255, 150, 150))
  pal_hi.push(cw_rgb(145, 182, 255))
  pal_hi.push(cw_rgb(255, 208, 125))

  pal_lo.push(cw_rgb(0, 118, 142))
  pal_lo.push(cw_rgb(150, 112, 0))
  pal_lo.push(cw_rgb(88, 18, 148))
  pal_lo.push(cw_rgb(8, 118, 34))
  pal_lo.push(cw_rgb(138, 8, 20))
  pal_lo.push(cw_rgb(14, 34, 142))
  pal_lo.push(cw_rgb(148, 68, 0))

  pal_dim.push(cw_rgb(0, 58, 64))
  pal_dim.push(cw_rgb(68, 58, 0))
  pal_dim.push(cw_rgb(42, 14, 62))
  pal_dim.push(cw_rgb(8, 58, 20))
  pal_dim.push(cw_rgb(62, 10, 16))
  pal_dim.push(cw_rgb(10, 24, 68))
  pal_dim.push(cw_rgb(68, 36, 6))

  # Build the unique rotations for each piece and their bounding boxes.
  shapes = []
  rot_bounds = []
  var t = 0
  while t < 7
    var rots = []
    var bounds = []
    var cur = BASE_SHAPES[t]
    var max_rots = 4
    if t == 0 || t == 3 || t == 4
      max_rots = 2
    elif t == 1
      max_rots = 1
    end
    var r = 0
    while r < max_rots
      rots.push(cur)
      var minx = 4
      var maxx = -1
      var miny = 4
      var maxy = -1
      var i = 0
      while i < 4
        var dx = cur[i * 2]
        var dy = cur[i * 2 + 1]
        if dx < minx
          minx = dx
        end
        if dx > maxx
          maxx = dx
        end
        if dy < miny
          miny = dy
        end
        if dy > maxy
          maxy = dy
        end
        i = i + 1
      end
      bounds.push([minx, maxx, miny, maxy])
      var nxt = []
      i = 0
      while i < 4
        var dx = cur[i * 2]
        var dy = cur[i * 2 + 1]
        nxt.push(3 - dy)
        nxt.push(dx)
        i = i + 1
      end
      cur = nxt
      r = r + 1
    end
    shapes.push(rots)
    rot_bounds.push(bounds)
    t = t + 1
  end

  bag = [0, 1, 2, 3, 4, 5, 6]
  shuffle_bag()
  last_ms = cw_millis()
  start_game()
  cw_clear(0x0000)
end


def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  if state == 0
    update_play(dt)
  elif state == 1
    clear_t = clear_t + dt
    if clear_t >= CLEAR_MS
      var cleared = size(clear_rows)
      var pts = 0
      if cleared == 1
        pts = 40
      elif cleared == 2
        pts = 100
      elif cleared == 3
        pts = 300
      elif cleared >= 4
        pts = 1200
      end
      score = score + pts * (level + 1)
      if score > 999999
        score = 999999
      end
      lines_total = lines_total + cleared
      level = lines_total / LINES_PER_LEVEL
      collapse_rows(clear_rows)
      clear_rows = []
      state = 0
      spawn_piece()
    end
  else
    reset_acc = reset_acc + dt
    while reset_acc >= RESET_ROW_MS
      reset_acc = reset_acc - RESET_ROW_MS
      if reset_row >= 0
        var x = 0
        while x < BW
          board[reset_row * BW + x] = 0
          x = x + 1
        end
        reset_row = reset_row - 1
      end
    end
    if reset_row < 0
      start_game()
    end
  end

  cw_clear(0x0000)
  draw_board()
  draw_sidebar(now)
end
