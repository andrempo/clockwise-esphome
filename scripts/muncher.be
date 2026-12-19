# Muncher clockface in Berry.
#
# Port of the legacy cw-cf-0x05 C++ face: a 12x12 tile maze (5x5 px tiles)
# with a central black clock box, two ghosts (Blinky red, Pinky cyan), pellets
# and power pellets. Muncher is driven by BFS pathfinding: it clears normal
# pellets first, hunts ghosts while invincible, flees nearby ghosts, and goes
# for a power pellet when a ghost is in range. Ghosts alternate 14s chase /
# 6s scatter, with Pinky ambushing four tiles ahead of Muncher.

import string

# --- Colours (RGB565) -------------------------------------------------------
var C_BLACK = 0x0000
var C_WALL = 0x0016
var C_FOOD = 0xB58C
var C_SUPER = 0xFBE0
var C_CLOCK = 0xFE40
var C_DATE = 0xAD55
var C_PACMAN = 0xFE40
var C_GHOST_BLINKY = 0xF800
var C_GHOST_PINKY = 0x07FF
var C_GHOST_BLUE = 0x001F
var C_GHOST_WHITE = 0xFFFF
var C_GHOST_FLASH_EYE = 0xF800
var C_EYE_YELLOW = 0xFE40
var C_EYE_WHITE = 0xFFFF

# --- Map / directions -------------------------------------------------------
var MAP_SIZE = 12
var GHOST_COUNT = 2
var TICK_MS = 75
var GHOST_RESPAWN_MS = 3000
var INVINCIBLE_MS = 7000

# Block types (same as the C++ face)
var EMPTY = 0
var FOOD = 1
var WALL = 2
var GATE = 3
var SUPER_FOOD = 4
var CLOCK = 5
var OUT_OF_MAP = 99

# Direction enum order: RIGHT, LEFT, UP, DOWN
var DIR_RIGHT = 0
var DIR_LEFT = 1
var DIR_UP = 2
var DIR_DOWN = 3
var DR = [0, 0, -1, 1]
var DC = [1, -1, 0, 0]
var OPPOSITE = [DIR_LEFT, DIR_RIGHT, DIR_DOWN, DIR_UP]

var STATE_MOVING = 0
var STATE_INVENCIBLE = 1

# Original map with the MUNCHER (7) and GHOST (6) spawn cells as EMPTY.
var MAP_BASE = [
  [4,1,1,1,1,1,0,1,1,1,1,4],
  [1,2,2,1,2,2,2,2,1,2,2,1],
  [1,1,1,1,1,2,2,1,1,1,1,1],
  [2,1,5,5,5,5,5,5,5,5,1,2],
  [2,1,5,5,5,5,5,5,5,5,1,2],
  [1,1,5,5,5,5,5,5,5,5,1,1],
  [1,1,5,5,5,5,5,5,5,5,1,1],
  [2,1,5,5,5,5,5,5,5,5,1,2],
  [2,1,5,5,5,5,5,5,5,5,1,2],
  [1,1,1,1,1,2,2,1,1,1,1,1],
  [1,2,2,1,2,2,2,2,1,2,2,1],
  [4,1,1,1,1,0,1,1,0,1,1,4]
]

var PAC_START_X = 32
var PAC_START_Y = 2
var GHOST_START_X = [27, 42]
var GHOST_START_Y = [57, 57]
var GHOST_COLORS = [C_GHOST_BLINKY, C_GHOST_PINKY]
var GHOST_PERSONALITIES = [0, 1]   # 0 = BLINKY, 1 = PINKY

var MONTHS = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
              "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

# --- Clock digits: 3x5 bitmask rows, rendered at 2x scale (6x10 px) --------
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
  [7, 5, 7, 1, 7]
]

# --- Sprites ----------------------------------------------------------------
# Muncher base frame masks (5x5), facing RIGHT.
var PAC_BASE_0 = [
  0,1,1,1,0,
  1,1,0,1,1,
  1,1,1,1,1,
  1,1,1,1,1,
  0,1,1,1,0
]
var PAC_BASE_1 = [
  0,1,1,1,1,
  1,1,0,1,0,
  1,1,1,0,0,
  1,1,1,1,0,
  0,1,1,1,1
]

# Ghost body as flat RLE runs [dx, dy, w, h, ...], two skirt frames.
var GHOST_BODY_RLE = [
  [1,0,3,1, 0,1,5,1, 0,2,5,1, 0,3,5,1, 0,4,1,1, 2,4,1,1, 4,4,1,1],
  [1,0,3,1, 0,1,5,1, 0,2,5,1, 0,3,5,1, 1,4,1,1, 3,4,1,1]
]

# Eye pixels [x1, y1, x2, y2, ...] per direction (chasing), plus frightened.
var GHOST_EYES_DIR = [
  [2,1, 4,1],       # RIGHT
  [0,1, 2,1],       # LEFT
  [1,0, 3,0],       # UP
  [1,1, 3,1, 1,2, 3,2]  # DOWN
]
var GHOST_EYES_DEFAULT = [1,1, 3,1]

# BFS goal modes
var GOAL_NORMAL_FOOD = 0
var GOAL_ANY_FOOD = 1
var GOAL_TARGET = 2
var GOAL_SUPER_FOOD = 3

# --- Runtime state (fresh VM per activation, reset in setup()) --------------
var grid = []
var food_left = 0

var pac_x = PAC_START_X
var pac_y = PAC_START_Y
var pac_dir = DIR_RIGHT
var pac_frame = 1
var pac_iter = 0
var pac_state = STATE_MOVING
var pac_inv_until = 0

var gh_x = [27, 42]
var gh_y = [57, 57]
var gh_dir = [DIR_RIGHT, DIR_RIGHT]
var gh_frame = [1, 1]
var gh_iter = [0, 0]
var gh_active = [true, true]
var gh_respawn_at = [0, 0]
var gh_frightened = [false, false]

var digit_rle = []
var pac_spr = []

var bfs_vis = []
var bfs_par = []
var bfs_dst = []
var bfs_q = []

var last_tick_ms = 0

# --- Small helpers ----------------------------------------------------------
def absi(v)
  if v < 0
    return -v
  end
  return v
end

def opposite_dir(d)
  return OPPOSITE[d]
end

def pixel_to_grid(p)
  var v = p - 2
  if v >= 0
    return int(v / 5)
  end
  return int((v - 4) / 5)
end

def grid_to_pixel(g)
  return (g * 5) + 2
end

def overlaps(ax, ay, aw, ah, bx, by, bw, bh)
  return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by
end

def is_moving_block(b)
  # EMPTY, FOOD, GATE or SUPER_FOOD
  return b == EMPTY || b == FOOD || b == GATE || b == SUPER_FOOD
end

def is_blocking_block(b)
  return b == OUT_OF_MAP || b == WALL || b == CLOCK
end

def is_valid(r, c)
  if r < 0 || r >= MAP_SIZE || c < 0 || c >= MAP_SIZE
    return false
  end
  var b = grid[r][c]
  return b == EMPTY || b == FOOD || b == GATE || b == SUPER_FOOD
end

# --- Sprite / digit precomputation -----------------------------------------
def flip_mask(m)
  var out = []
  var r = 0
  while r < 5
    var c = 0
    while c < 5
      out.push(m[r * 5 + (4 - c)])
      c = c + 1
    end
    r = r + 1
  end
  return out
end

def rotate_mask(m)
  var out = []
  var r = 0
  while r < 5
    var c = 0
    while c < 5
      out.push(m[c * 5 + (4 - r)])
      c = c + 1
    end
    r = r + 1
  end
  return out
end

def mask_to_rle(m)
  var runs = []
  var r = 0
  while r < 5
    var c = 0
    while c < 5
      if m[r * 5 + c] != 0
        var start = c
        while c < 5 && m[r * 5 + c] != 0
          c = c + 1
        end
        runs.push(start)
        runs.push(r)
        runs.push(c - start)
        runs.push(1)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
  return runs
end

def build_digit_rle()
  digit_rle = []
  var d = 0
  while d < 10
    var runs = []
    var row = 0
    while row < 5
      var bits = DIGIT_MASKS[d][row]
      var col = 0
      while col < 3
        if ((bits >> (2 - col)) & 1) != 0
          var start = col
          while col < 3 && ((bits >> (2 - col)) & 1) != 0
            col = col + 1
          end
          runs.push(start * 2)
          runs.push(row * 2)
          runs.push((col - start) * 2)
          runs.push(2)
        else
          col = col + 1
        end
      end
      row = row + 1
    end
    digit_rle.push(runs)
    d = d + 1
  end
end

def build_sprite_tables()
  pac_spr = []
  var d = 0
  while d < 4
    var f = 0
    while f < 2
      var m = PAC_BASE_0
      if f == 1
        m = PAC_BASE_1
      end
      if d == DIR_LEFT
        m = flip_mask(m)
      elif d == DIR_DOWN
        m = flip_mask(m)
        m = rotate_mask(m)
        m = flip_mask(m)
      elif d == DIR_UP
        m = rotate_mask(m)
      end
      pac_spr.push(mask_to_rle(m))
      f = f + 1
    end
    d = d + 1
  end
end

# --- Map / movement helpers -------------------------------------------------
def reset_grid()
  grid = []
  food_left = 0
  var r = 0
  while r < MAP_SIZE
    var row = []
    var c = 0
    while c < MAP_SIZE
      var v = MAP_BASE[r][c]
      row.push(v)
      if v == FOOD || v == SUPER_FOOD
        food_left = food_left + 1
      end
      c = c + 1
    end
    grid.push(row)
    r = r + 1
  end
end

def reset_game()
  reset_grid()
  pac_x = PAC_START_X
  pac_y = PAC_START_Y
  pac_dir = DIR_RIGHT
  pac_frame = 1
  pac_iter = 0
  pac_state = STATE_MOVING
  pac_inv_until = 0

  gh_x = [GHOST_START_X[0], GHOST_START_X[1]]
  gh_y = [GHOST_START_Y[0], GHOST_START_Y[1]]
  gh_dir = [DIR_RIGHT, DIR_RIGHT]
  gh_frame = [1, 1]
  gh_iter = [0, 0]
  gh_active = [true, true]
  gh_respawn_at = [0, 0]
  gh_frightened = [false, false]
end

def is_at_grid_junction(x, y)
  return ((x - 2) % 5 == 0) && ((y - 2) % 5 == 0)
end

def can_move(x, y, d)
  var nx = x
  var ny = y
  if d == DIR_RIGHT
    nx = nx + 1
  elif d == DIR_LEFT
    nx = nx - 1
  elif d == DIR_UP
    ny = ny - 1
  elif d == DIR_DOWN
    ny = ny + 1
  end

  var r0 = pixel_to_grid(ny)
  var r1 = pixel_to_grid(ny + 4)
  var c0 = pixel_to_grid(nx)
  var c1 = pixel_to_grid(nx + 4)

  var rr = r0
  while rr <= r1
    var cc = c0
    while cc <= c1
      if rr < 0 || rr >= MAP_SIZE || cc < 0 || cc >= MAP_SIZE
        return false
      end
      var b = grid[rr][cc]
      if b == WALL || b == CLOCK
        return false
      end
      cc = cc + 1
    end
    rr = rr + 1
  end
  return true
end

# --- BFS pathfinding --------------------------------------------------------
def bfs_find(sr, sc, mode, tr, tc, max_steps)
  var i = 0
  var total = MAP_SIZE * MAP_SIZE
  while i < total
    bfs_vis[i] = 0
    bfs_par[i] = -1
    bfs_dst[i] = 0
    i = i + 1
  end

  var start_idx = sr * MAP_SIZE + sc
  var head = 0
  var tail = 1
  bfs_q[0] = start_idx
  bfs_vis[start_idx] = 1

  while head < tail
    var cur = bfs_q[head]
    head = head + 1
    var cr = int(cur / MAP_SIZE)
    var cc = cur % MAP_SIZE

    if cur != start_idx
      var is_goal = false
      if mode == GOAL_NORMAL_FOOD
        is_goal = grid[cr][cc] == FOOD
      elif mode == GOAL_ANY_FOOD
        is_goal = grid[cr][cc] == FOOD || grid[cr][cc] == SUPER_FOOD
      elif mode == GOAL_TARGET
        is_goal = cr == tr && cc == tc
      else
        is_goal = grid[cr][cc] == SUPER_FOOD
      end

      if is_goal
        # Trace back to the step immediately after the start cell.
        var node = cur
        var guard = 0
        while bfs_par[node] != start_idx
          node = bfs_par[node]
          if node < 0
            return -1
          end
          guard = guard + 1
          if guard > total
            return -1
          end
        end
        var nr = int(node / MAP_SIZE)
        var nc = node % MAP_SIZE
        if nr > sr
          return DIR_DOWN
        elif nr < sr
          return DIR_UP
        elif nc > sc
          return DIR_RIGHT
        elif nc < sc
          return DIR_LEFT
        end
        return -1
      end
    end

    if max_steps > 0 && bfs_dst[cur] >= max_steps
      continue
    end

    var d = 0
    while d < 4
      var nr = cr + DR[d]
      var nc = cc + DC[d]
      if is_valid(nr, nc)
        var ni = nr * MAP_SIZE + nc
        if bfs_vis[ni] == 0
          bfs_vis[ni] = 1
          bfs_par[ni] = cur
          bfs_dst[ni] = bfs_dst[cur] + 1
          if tail >= total
            return -1
          end
          bfs_q[tail] = ni
          tail = tail + 1
        end
      end
      d = d + 1
    end
  end
  return -1
end

def find_path_to(sr, sc, tr, tc)
  return bfs_find(sr, sc, GOAL_TARGET, tr, tc, 0)
end

def find_food_dir(sr, sc)
  var d = bfs_find(sr, sc, GOAL_NORMAL_FOOD, 0, 0, 0)
  if d >= 0
    return d
  end
  return bfs_find(sr, sc, GOAL_ANY_FOOD, 0, 0, 0)
end

def choose_food_direction_from_neighbors(r, c)
  var d = 0
  while d < 4
    var nr = r + DR[d]
    var nc = c + DC[d]
    if is_valid(nr, nc) && can_move(pac_x, pac_y, d)
      if find_food_dir(nr, nc) >= 0
        return d
      end
    end
    d = d + 1
  end
  return -1
end

# --- Muncher AI helpers ------------------------------------------------------
def nearest_ghost(r, c)
  var best = -1
  var best_dist = 999
  var gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      var gr = pixel_to_grid(gh_y[gi])
      var gc = pixel_to_grid(gh_x[gi])
      var dist = absi(r - gr) + absi(c - gc)
      if dist < best_dist
        best_dist = dist
        best = gi
      end
    end
    gi = gi + 1
  end
  return best
end

def flee_direction(er, ec, cur_dir, tr, tc, allow_uturn)
  var best = cur_dir
  var max_dist = -1
  var opposite = opposite_dir(cur_dir)

  var d = 0
  while d < 4
    var nr = er + DR[d]
    var nc = ec + DC[d]
    if is_valid(nr, nc)
      if allow_uturn || d != opposite
        var dist = absi(nr - tr) + absi(nc - tc)
        if dist > max_dist
          max_dist = dist
          best = d
        end
      end
    end
    d = d + 1
  end

  if max_dist == -1
    d = 0
    while d < 4
      var nr = er + DR[d]
      var nc = ec + DC[d]
      if is_valid(nr, nc)
        var dist = absi(nr - tr) + absi(nc - tc)
        if dist > max_dist
          max_dist = dist
          best = d
        end
      end
      d = d + 1
    end
  end

  return best
end

def flee_direction_multi(er, ec, cur_dir, allow_uturn)
  var sum_r = 0.0
  var sum_c = 0.0
  var gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      var gr = pixel_to_grid(gh_y[gi])
      var gc = pixel_to_grid(gh_x[gi])
      var dist = absi(er - gr) + absi(ec - gc)
      if dist <= 4 && dist > 0
        var weight = 1.5 - dist / 4.0
        sum_r = sum_r + (er - gr) * weight
        sum_c = sum_c + (ec - gc) * weight
      end
    end
    gi = gi + 1
  end

  if sum_r == 0.0 && sum_c == 0.0
    return cur_dir
  end

  if absi(sum_r) < 0.001 && absi(sum_c) < 0.001
    var idx = nearest_ghost(er, ec)
    if idx >= 0
      var gr = pixel_to_grid(gh_y[idx])
      var gc = pixel_to_grid(gh_x[idx])
      return flee_direction(er, ec, cur_dir, gr, gc, true)
    end
    return cur_dir
  end

  var best = cur_dir
  var best_dot = -9999.0
  var opposite = opposite_dir(cur_dir)
  var d = 0
  while d < 4
    if allow_uturn || d != opposite
      var nr = er + DR[d]
      var nc = ec + DC[d]
      if is_valid(nr, nc)
        var dot = DR[d] * sum_r + DC[d] * sum_c
        if dot > best_dot
          best_dot = dot
          best = d
        end
      end
    end
    d = d + 1
  end

  if best_dot == -9999.0
    d = 0
    while d < 4
      var nr = er + DR[d]
      var nc = ec + DC[d]
      if is_valid(nr, nc)
        best = d
        break
      end
      d = d + 1
    end
  end
  return best
end

def direction_safety_score(er, ec, d)
  var nr = er + DR[d]
  var nc = ec + DC[d]
  if !is_valid(nr, nc)
    return -1
  end
  var min_dist = 999
  var gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      var gr = pixel_to_grid(gh_y[gi])
      var gc = pixel_to_grid(gh_x[gi])
      var dist = absi(nr - gr) + absi(nc - gc)
      if dist < min_dist
        min_dist = dist
      end
    end
    gi = gi + 1
  end
  return min_dist
end

def prefer_food_while_fleeing(er, ec, flee_dir, safety_margin)
  var flee_score = direction_safety_score(er, ec, flee_dir)
  var best_dir = flee_dir
  var best_score = -1
  var d = 0
  while d < 4
    var nr = er + DR[d]
    var nc = ec + DC[d]
    if is_valid(nr, nc) && can_move(pac_x, pac_y, d) && grid[nr][nc] == FOOD
      var food_score = direction_safety_score(er, ec, d)
      if food_score >= 0 && food_score + safety_margin >= flee_score && food_score > best_score
        best_score = food_score
        best_dir = d
      end
    end
    d = d + 1
  end
  return best_dir
end

def safest_direction(er, ec)
  var best_dir = DIR_RIGHT
  var best_score = -1
  var best_has_food = false
  var d = 0
  while d < 4
    var nr = er + DR[d]
    var nc = ec + DC[d]
    if is_valid(nr, nc)
      var min_dist = 999
      var gi = 0
      while gi < GHOST_COUNT
        if gh_active[gi]
          var gr = pixel_to_grid(gh_y[gi])
          var gc = pixel_to_grid(gh_x[gi])
          var dist = absi(nr - gr) + absi(nc - gc)
          if dist < min_dist
            min_dist = dist
          end
        end
        gi = gi + 1
      end
      var blk = grid[nr][nc]
      var has_food = (blk == FOOD || blk == SUPER_FOOD)
      if min_dist > best_score || (min_dist == best_score && has_food && !best_has_food)
        best_score = min_dist
        best_dir = d
        best_has_food = has_food
      end
    end
    d = d + 1
  end

  if best_score < 0
    d = 0
    while d < 4
      var nr = er + DR[d]
      var nc = ec + DC[d]
      if is_valid(nr, nc)
        return d
      end
      d = d + 1
    end
  end
  return best_dir
end

def ghost_direction_dot_product(ghost_dir, dr, dc)
  return DR[ghost_dir] * dr + DC[ghost_dir] * dc
end

# --- Muncher decision helpers ------------------------------------------------
def next_block_dir(d)
  var r = pixel_to_grid(pac_y)
  var c = pixel_to_grid(pac_x)
  var nr = r + DR[d]
  var nc = c + DC[d]
  if nr < 0 || nr >= MAP_SIZE || nc < 0 || nc >= MAP_SIZE
    return OUT_OF_MAP
  end
  return grid[nr][nc]
end

def turn_random()
  var i = 0
  while i < 4
    var d = (cw_random(4) + i) % 4
    if is_moving_block(next_block_dir(d)) && can_move(pac_x, pac_y, d)
      pac_dir = d
      return
    end
    i = i + 1
  end
end

def direction_decision()
  var r = pixel_to_grid(pac_y)
  var c = pixel_to_grid(pac_x)
  var d = find_food_dir(r, c)
  if d >= 0 && can_move(pac_x, pac_y, d)
    if d != pac_dir
      pac_dir = d
    end
    return
  end

  var neighbor_dir = choose_food_direction_from_neighbors(r, c)
  if neighbor_dir >= 0
    if neighbor_dir != pac_dir
      pac_dir = neighbor_dir
    end
    return
  end

  if !is_moving_block(next_block_dir(pac_dir))
    turn_random()
  end
  if is_blocking_block(next_block_dir(pac_dir))
    turn_random()
  end
end

# --- Pinky ambush target ----------------------------------------------------
def pinky_ambush_target(pr, pc, pdir)
  var tr = pr
  var tc = pc
  var found_forward = false
  var step = 1
  while step <= 4
    var r = pr + DR[pdir] * step
    var c = pc + DC[pdir] * step
    if r < 0 || r >= MAP_SIZE || c < 0 || c >= MAP_SIZE || !is_valid(r, c)
      break
    end
    tr = r
    tc = c
    found_forward = true
    step = step + 1
  end
  if found_forward
    return [tr, tc]
  end

  # Flank 2 tiles perpendicular to Muncher's direction.
  var offsets = [[-2, 0], [2, 0]]
  if pdir == DIR_UP || pdir == DIR_DOWN
    offsets = [[0, -2], [0, 2]]
  end
  var k = 0
  while k < 2
    var r = pr + offsets[k][0]
    var c = pc + offsets[k][1]
    if r >= 0 && r < MAP_SIZE && c >= 0 && c < MAP_SIZE && is_valid(r, c)
      return [r, c]
    end
    k = k + 1
  end
  return [pr, pc]
end

# --- Ghost AI ---------------------------------------------------------------
def ghost_decision(gi, now)
  var gr = pixel_to_grid(gh_y[gi])
  var gc = pixel_to_grid(gh_x[gi])
  var pr = pixel_to_grid(pac_y)
  var pc = pixel_to_grid(pac_x)
  var cur_dir = gh_dir[gi]

  if pac_state == STATE_INVENCIBLE
    var allow_uturn = !gh_frightened[gi]
    var best = flee_direction(gr, gc, cur_dir, pr, pc, allow_uturn)
    if best != cur_dir
      if can_move(gh_x[gi], gh_y[gi], best)
        gh_dir[gi] = best
      end
    elif !can_move(gh_x[gi], gh_y[gi], cur_dir)
      var d = 0
      while d < 4
        if d != cur_dir && can_move(gh_x[gi], gh_y[gi], d)
          gh_dir[gi] = d
          break
        end
        d = d + 1
      end
    end
    return
  end

  var scatter = int(now / 1000) % 20 >= 14
  var target_r = pr
  var target_c = pc

  if scatter
    if GHOST_PERSONALITIES[gi] == 0
      target_r = 0
      target_c = 11
    else
      target_r = 11
      target_c = 0
    end
  else
    if GHOST_PERSONALITIES[gi] == 0
      target_r = pr
      target_c = pc
    else
      var tgt = pinky_ambush_target(pr, pc, pac_dir)
      target_r = tgt[0]
      target_c = tgt[1]
    end
  end

  var next_move = find_path_to(gr, gc, target_r, target_c)
  if next_move >= 0
    var opposite = opposite_dir(cur_dir)
    if next_move == opposite
      var best_alt = next_move
      var best_dist = 999
      var d = 0
      while d < 4
        if d != opposite
          var nr = gr + DR[d]
          var nc = gc + DC[d]
          if is_valid(nr, nc)
            var dist = absi(nr - target_r) + absi(nc - target_c)
            if dist < best_dist
              best_dist = dist
              best_alt = d
            end
          end
        end
        d = d + 1
      end
      if best_dist < 999
        next_move = best_alt
      end
    end

    if can_move(gh_x[gi], gh_y[gi], next_move)
      if next_move != cur_dir
        gh_dir[gi] = next_move
      end
    else
      var opposite2 = opposite_dir(cur_dir)
      var turned = false
      var d = 0
      while d < 4 && !turned
        if d != opposite2
          if can_move(gh_x[gi], gh_y[gi], d)
            if d != cur_dir
              gh_dir[gi] = d
            end
            turned = true
          end
        end
        d = d + 1
      end
      if !turned
        if can_move(gh_x[gi], gh_y[gi], opposite2)
          gh_dir[gi] = opposite2
        else
          d = 0
          while d < 4
            if can_move(gh_x[gi], gh_y[gi], d)
              gh_dir[gi] = d
              break
            end
            d = d + 1
          end
        end
      end
    end
  else
    var handled = false
    if scatter
      var alt = find_path_to(gr, gc, pr, pc)
      if alt >= 0 && can_move(gh_x[gi], gh_y[gi], alt)
        if alt != cur_dir
          gh_dir[gi] = alt
        end
        handled = true
      end
    end

    if !handled
      var nr = gr + DR[cur_dir]
      var nc = gc + DC[cur_dir]
      if !is_valid(nr, nc)
        var start_idx = cw_random(4)
        var turned = false
        var k = 0
        while k < 4 && !turned
          var td = (start_idx + k) % 4
          var r2 = gr + DR[td]
          var c2 = gc + DC[td]
          if is_valid(r2, c2) && can_move(gh_x[gi], gh_y[gi], td)
            gh_dir[gi] = td
            turned = true
          end
          k = k + 1
        end
        if !turned
          gh_dir[gi] = opposite_dir(cur_dir)
        end
      end
    end
  end
end

# --- Collisions / respawn ---------------------------------------------------
def handle_pacman_death(gi, now)
  pac_x = PAC_START_X
  pac_y = PAC_START_Y
  pac_dir = DIR_RIGHT
  pac_state = STATE_MOVING
  pac_inv_until = 0

  gh_active[gi] = false
  gh_frightened[gi] = false
  gh_respawn_at[gi] = now + GHOST_RESPAWN_MS
end

def handle_ghost_eaten(gi, now)
  gh_active[gi] = false
  gh_frightened[gi] = false
  gh_respawn_at[gi] = now + GHOST_RESPAWN_MS
end

def check_collisions(now)
  var death = false
  var gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      if overlaps(pac_x, pac_y, 5, 5, gh_x[gi], gh_y[gi], 5, 5)
        if pac_state == STATE_INVENCIBLE
          handle_ghost_eaten(gi, now)
        else
          handle_pacman_death(gi, now)
          death = true
          break
        end
      end
    end
    gi = gi + 1
  end
  return death
end

def respawn_ghost(gi, now)
  var pr = pixel_to_grid(pac_y)
  var pc = pixel_to_grid(pac_x)
  var positions = []

  var r = 0
  while r < MAP_SIZE
    var c = 0
    while c < MAP_SIZE
      if is_valid(r, c)
        var occupied = false
        var k = 0
        while k < GHOST_COUNT
          if k != gi && gh_active[k]
            var gr = pixel_to_grid(gh_y[k])
            var gc = pixel_to_grid(gh_x[k])
            if gr == r && gc == c
              occupied = true
              break
            end
          end
          k = k + 1
        end
        if !occupied && (absi(r - pr) + absi(c - pc) > 2)
          positions.push([r, c])
        end
      end
      c = c + 1
    end
    r = r + 1
  end

  if size(positions) == 0
    r = 0
    while r < MAP_SIZE
      var c = 0
      while c < MAP_SIZE
        if is_valid(r, c)
          var occupied = false
          var k = 0
          while k < GHOST_COUNT
            if k != gi && gh_active[k]
              var gr = pixel_to_grid(gh_y[k])
              var gc = pixel_to_grid(gh_x[k])
              if gr == r && gc == c
                occupied = true
                break
              end
            end
            k = k + 1
          end
          if !occupied && (r != pr || c != pc)
            positions.push([r, c])
          end
        end
        c = c + 1
      end
      r = r + 1
    end
  end

  var spawn_r = pr
  var spawn_c = pc
  if size(positions) > 0
    var pick = positions[cw_random(size(positions))]
    spawn_r = pick[0]
    spawn_c = pick[1]
  end

  gh_x[gi] = grid_to_pixel(spawn_c)
  gh_y[gi] = grid_to_pixel(spawn_r)
  gh_frightened[gi] = false

  var initial = DIR_LEFT
  var d = 0
  while d < 4
    if is_valid(spawn_r + DR[d], spawn_c + DC[d])
      initial = d
      break
    end
    d = d + 1
  end
  gh_dir[gi] = initial
end

# --- Main 75 ms game tick ---------------------------------------------------
def game_tick(now)
  if pac_state == STATE_INVENCIBLE && now >= pac_inv_until
    pac_state = STATE_MOVING
    pac_inv_until = 0
  end

  # 1. Muncher movement decision at grid junctions.
  if is_at_grid_junction(pac_x, pac_y)
    var pr = pixel_to_grid(pac_y)
    var pc = pixel_to_grid(pac_x)

    var current = grid[pr][pc]
    grid[pr][pc] = EMPTY
    if current == FOOD || current == SUPER_FOOD
      if food_left > 0
        food_left = food_left - 1
      end
    end
    if current == SUPER_FOOD
      pac_state = STATE_INVENCIBLE
      pac_inv_until = now + INVINCIBLE_MS
    end

    if pac_state == STATE_INVENCIBLE
      var idx = nearest_ghost(pr, pc)
      if idx >= 0
        var gr = pixel_to_grid(gh_y[idx])
        var gc = pixel_to_grid(gh_x[idx])
        var d = find_path_to(pr, pc, gr, gc)
        if d >= 0 && can_move(pac_x, pac_y, d)
          if d != pac_dir
            pac_dir = d
          end
        else
          direction_decision()
        end
      else
        direction_decision()
      end
    else
      var tier1 = false
      var tier2 = false
      var gi = 0
      while gi < GHOST_COUNT
        if gh_active[gi]
          var gr = pixel_to_grid(gh_y[gi])
          var gc = pixel_to_grid(gh_x[gi])
          var raw = absi(pr - gr) + absi(pc - gc)
          var dir_dot = ghost_direction_dot_product(gh_dir[gi], pr - gr, pc - gc)
          var effective = raw
          if dir_dot > 0
            effective = effective - 1
          end
          if raw <= 2
            effective = effective - 1
          end
          if effective <= 3
            tier1 = true
          end
          if !tier1 && raw <= 4
            tier2 = true
          end
        end
        gi = gi + 1
      end

      if tier1
        var flee = flee_direction_multi(pr, pc, pac_dir, true)
        flee = prefer_food_while_fleeing(pr, pc, flee, 1)
        if is_valid(pr + DR[flee], pc + DC[flee]) && can_move(pac_x, pac_y, flee)
          if flee != pac_dir
            pac_dir = flee
          end
        else
          var safe = safest_direction(pr, pc)
          safe = prefer_food_while_fleeing(pr, pc, safe, 1)
          if safe != pac_dir && can_move(pac_x, pac_y, safe)
            pac_dir = safe
          end
        end
      elif tier2
        var sd = bfs_find(pr, pc, GOAL_SUPER_FOOD, 0, 0, 12)
        if sd >= 0
          if can_move(pac_x, pac_y, sd)
            if sd != pac_dir
              pac_dir = sd
            end
          end
        else
          var flee2 = flee_direction_multi(pr, pc, pac_dir, false)
          flee2 = prefer_food_while_fleeing(pr, pc, flee2, 1)
          if is_valid(pr + DR[flee2], pc + DC[flee2]) && can_move(pac_x, pac_y, flee2)
            if flee2 != pac_dir
              pac_dir = flee2
            end
          else
            var safe2 = safest_direction(pr, pc)
            if safe2 != pac_dir && can_move(pac_x, pac_y, safe2)
              pac_dir = safe2
            end
          end
        end
      else
        var fd = find_food_dir(pr, pc)
        if fd >= 0 && can_move(pac_x, pac_y, fd)
          if fd != pac_dir
            pac_dir = fd
          end
        else
          direction_decision()
        end
      end
    end

    if food_left <= 0
      reset_game()
      return
    end
  else
    # Wall guard between junctions.
    if !can_move(pac_x, pac_y, pac_dir)
      pac_dir = opposite_dir(pac_dir)
    end
  end

  # 2. Ghost respawn timers and movement decisions.
  var gi = 0
  while gi < GHOST_COUNT
    if !gh_active[gi] && gh_respawn_at[gi] != 0 && now >= gh_respawn_at[gi]
      respawn_ghost(gi, now)
      gh_active[gi] = true
      gh_respawn_at[gi] = 0
    end
    gi = gi + 1
  end

  gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      if is_at_grid_junction(gh_x[gi], gh_y[gi])
        ghost_decision(gi, now)
      else
        if !can_move(gh_x[gi], gh_y[gi], gh_dir[gi])
          gh_dir[gi] = opposite_dir(gh_dir[gi])
        end
      end
    end
    gi = gi + 1
  end

  # 3. Pre-move collisions, then movement, then post-move collisions.
  var death = check_collisions(now)
  if !death
    if pac_state == STATE_MOVING || pac_state == STATE_INVENCIBLE
      pac_x = pac_x + DC[pac_dir]
      pac_y = pac_y + DR[pac_dir]
    end
    if (pac_iter % 3) == 0
      pac_frame = 1 - pac_frame
    end
    pac_iter = pac_iter + 1

    gi = 0
    while gi < GHOST_COUNT
      if gh_active[gi]
        gh_x[gi] = gh_x[gi] + DC[gh_dir[gi]]
        gh_y[gi] = gh_y[gi] + DR[gh_dir[gi]]
        if (gh_iter[gi] % 3) == 0
          gh_frame[gi] = 1 - gh_frame[gi]
        end
        gh_iter[gi] = gh_iter[gi] + 1
      end
      gi = gi + 1
    end

    check_collisions(now)
  end

  var is_invincible = pac_state == STATE_INVENCIBLE
  gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      gh_frightened[gi] = is_invincible
    end
    gi = gi + 1
  end
end

# --- Rendering --------------------------------------------------------------

# Tiny 3x5 arcade pixel font for the in-panel "1UP" label and date.
var MINI_CHARS = " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
var MINI_ROWS = [
  [0, 0, 0, 0, 0],  # space
  [7, 5, 5, 5, 7],  # 0
  [2, 6, 2, 2, 7],  # 1
  [7, 1, 7, 4, 7],  # 2
  [7, 1, 7, 1, 7],  # 3
  [5, 5, 7, 1, 1],  # 4
  [7, 4, 7, 1, 7],  # 5
  [7, 4, 7, 5, 7],  # 6
  [7, 1, 1, 1, 1],  # 7
  [7, 5, 7, 5, 7],  # 8
  [7, 5, 7, 1, 7],  # 9
  [2, 5, 7, 5, 5],  # A
  [6, 5, 6, 5, 6],  # B
  [3, 4, 4, 4, 3],  # C
  [6, 5, 5, 5, 6],  # D
  [7, 4, 6, 4, 7],  # E
  [7, 4, 6, 4, 4],  # F
  [3, 4, 5, 5, 3],  # G
  [5, 5, 7, 5, 5],  # H
  [7, 2, 2, 2, 7],  # I
  [1, 1, 1, 5, 2],  # J
  [5, 5, 6, 5, 5],  # K
  [4, 4, 4, 4, 7],  # L
  [5, 7, 7, 5, 5],  # M
  [5, 7, 7, 7, 5],  # N
  [2, 5, 5, 5, 2],  # O
  [6, 5, 6, 4, 4],  # P
  [2, 5, 5, 7, 3],  # Q
  [6, 5, 6, 5, 5],  # R
  [3, 4, 2, 1, 6],  # S
  [7, 2, 2, 2, 2],  # T
  [5, 5, 5, 5, 7],  # U
  [5, 5, 5, 5, 2],  # V
  [5, 5, 7, 7, 5],  # W
  [5, 5, 2, 5, 5],  # X
  [5, 5, 2, 2, 2],  # Y
  [7, 1, 2, 4, 7]   # Z
]

def mini_index(ch)
  var i = 0
  while i < size(MINI_CHARS)
    if MINI_CHARS[i] == ch
      return i
    end
    i = i + 1
  end
  return 0
end

def draw_mini_text(x, y, text, col)
  var i = 0
  while i < size(text)
    var ch = text[i]
    if ch != " "
      var rows = MINI_ROWS[mini_index(ch)]
      var r = 0
      while r < 5
        var bits = rows[r]
        var c = 0
        while c < 3
          if ((bits >> (2 - c)) & 1) != 0
            cw_pixel(x + i * 4 + c, y + r, col)
          end
          c = c + 1
        end
        r = r + 1
      end
    end
    i = i + 1
  end
end

def draw_clock(now)
  var hh = cw_hour()
  var mm = cw_minute()

  # Arcade score-panel styling: blinking "1UP" header, yellow score time
  # with a warm shadow, and the date in the same tiny arcade type.
  var col_shadow = cw_rgb(132, 58, 8)
  var h1 = int(hh / 10)
  var h2 = hh % 10
  var m1 = int(mm / 10)
  var m2 = mm % 10
  cw_draw_rle(16, 27, digit_rle[h1], col_shadow)
  cw_draw_rle(24, 27, digit_rle[h2], col_shadow)
  cw_draw_rle(36, 27, digit_rle[m1], col_shadow)
  cw_draw_rle(44, 27, digit_rle[m2], col_shadow)
  cw_draw_rle(15, 26, digit_rle[h1], C_CLOCK)
  cw_draw_rle(23, 26, digit_rle[h2], C_CLOCK)
  cw_draw_rle(35, 26, digit_rle[m1], C_CLOCK)
  cw_draw_rle(43, 26, digit_rle[m2], C_CLOCK)

  if (cw_second() % 2) == 0
    cw_fill_rect(32, 29, 2, 2, col_shadow)
    cw_fill_rect(32, 33, 2, 2, col_shadow)
    cw_fill_rect(31, 28, 2, 2, C_CLOCK)
    cw_fill_rect(31, 32, 2, 2, C_CLOCK)
  end

  # Blinking pink-red "1UP" header centered above the score digits.
  var up_col = cw_rgb(255, 96, 118)
  if (int(now / 600) % 2) == 0
    up_col = cw_rgb(124, 30, 40)
  end
  draw_mini_text(26, 20, "1UP", up_col)

  var m = cw_month()
  var ds = string.format("%s %d", MONTHS[m - 1], cw_day())
  var dw = size(ds) * 4 - 1
  var dx = 14 + int((36 - dw) / 2)
  draw_mini_text(dx, 38, ds, C_FOOD)
end

def draw_pacman()
  var color = C_PACMAN
  if pac_state == STATE_INVENCIBLE && (pac_iter % 2) == 0
    color = C_GHOST_WHITE
  end
  cw_draw_rle(pac_x, pac_y, pac_spr[pac_dir * 2 + pac_frame], color)
end

def draw_ghost(gi, now)
  var body = GHOST_COLORS[gi]
  var eye = C_EYE_WHITE
  var frightened = false

  if pac_state == STATE_INVENCIBLE
    frightened = true
    var time_left = pac_inv_until - now
    if time_left < 0
      time_left = 0
    end
    if time_left < 2000
      if (int(time_left / 250) % 2) == 0
        body = C_GHOST_WHITE
        eye = C_GHOST_FLASH_EYE
      else
        body = C_GHOST_BLUE
        eye = C_EYE_YELLOW
      end
    else
      body = C_GHOST_BLUE
      eye = C_EYE_YELLOW
    end
  end

  cw_draw_rle(gh_x[gi], gh_y[gi], GHOST_BODY_RLE[gh_frame[gi]], body)
  var eyes = GHOST_EYES_DIR[gh_dir[gi]]
  if frightened
    eyes = GHOST_EYES_DEFAULT
  end
  var i = 0
  var n = size(eyes)
  while i < n
    cw_fill_rect(gh_x[gi] + eyes[i], gh_y[gi] + eyes[i + 1], 1, 1, eye)
    i = i + 2
  end
end

def render(now)
  cw_clear(C_BLACK)
  cw_frame_rect(0, 0, 64, 64, C_WALL)
  cw_frame_rect(1, 1, 62, 62, C_WALL)

  var r = 0
  while r < MAP_SIZE
    var row = grid[r]
    var c = 0
    while c < MAP_SIZE
      var b = row[c]
      if b == WALL || b == CLOCK
        cw_fill_rect(c * 5 + 2, r * 5 + 2, 5, 5, C_WALL)
      elif b == FOOD
        cw_fill_rect(c * 5 + 3, r * 5 + 4, 3, 1, C_FOOD)
      elif b == SUPER_FOOD
        cw_fill_rect(c * 5 + 3, r * 5 + 3, 3, 3, C_SUPER)
      elif b == GATE
        cw_fill_rect(c * 5 + 3, r * 5 + 4, 3, 1, C_FOOD)
      end
      c = c + 1
    end
    r = r + 1
  end

  # Central black clock box (over the CLOCK cells).
  cw_fill_rect(14, 19, 36, 26, C_BLACK)
  draw_clock(now)

  draw_pacman()
  var gi = 0
  while gi < GHOST_COUNT
    if gh_active[gi]
      draw_ghost(gi, now)
    end
    gi = gi + 1
  end
end

# --- Script entry points ----------------------------------------------------
def setup()
  build_digit_rle()
  build_sprite_tables()

  bfs_vis = []
  bfs_par = []
  bfs_dst = []
  bfs_q = []
  var i = 0
  var total = MAP_SIZE * MAP_SIZE
  while i < total
    bfs_vis.push(0)
    bfs_par.push(-1)
    bfs_dst.push(0)
    bfs_q.push(0)
    i = i + 1
  end

  reset_game()
  last_tick_ms = cw_millis()
  cw_clear(C_BLACK)
end

def update()
  var now = cw_millis()
  if now < last_tick_ms || now - last_tick_ms >= TICK_MS
    game_tick(now)
    last_tick_ms = now
  end
  render(now)
end
