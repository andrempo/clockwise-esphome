# Blastmaze clockface in Berry.
#
# Classic 10x9 tile maze (6x6 px tiles, 60x54 px) below a slim 9 px HUD bar.
# Steel border blocks and pillars frame destructible brick blocks. A white/blue
# The bomber wanders the corridors via BFS, places round black bombs next to
# bricks, and flees before the 1.5 s fuse burns out. Bombs burst into a
# cross-shaped flame that destroys bricks, stuns/flashes balloon enemies and
# occasionally reveals a green power-up gem. Bricks regenerate into a fresh
# connected layout after a few bricks are cleared or on a round timeout.
#
# The clock is deliberately tiny: "TIME HH:MM" on the top HUD bar in 1x pixel
# font, with a blinking colon. The bottom border row (y=57..62) is decorative.

import string

# --- Palette (RGB565) -------------------------------------------------------
var C_FLOOR_A = 0x0863
var C_FLOOR_B = 0x10A4
var C_HUD_BG = 0x08C6
var C_HUD_LINE = 0x1A2F
var C_HUD_LABEL = 0x5DBB
var C_HUD_TIME = 0xFFFF
var C_STEEL = 0x7C32
var C_STEEL_HI = 0xCEBC
var C_STEEL_LO = 0x3A0A
var C_BRICK = 0x99E4
var C_BRICK_HI = 0xD347
var C_BRICK_DARK = 0x48C2
var C_HERO_BLUE = 0x2AFD
var C_HERO_WHITE = 0xFFFF
var C_EYE = 0x0000
var C_PINK = 0xFB56
var C_PINK_DIM = 0xB9F0
var C_WHITE = 0xF7BF
var C_WHITE_DIM = 0xAE1B
var C_FIRE_RED = 0xE900
var C_FIRE_ORANGE = 0xFC00
var C_FIRE_YELLOW = 0xFF23
var C_FIRE_WHITE = 0xFFFF
var C_POWER = 0x1708
var C_POWER_HI = 0xBFFA
var C_BOMB_RIM = 0x6BD1
var C_BOMB_BLACK = 0x0000
var C_BOMB_HI = 0xE79F
var C_SPARK_RED = 0xF980
var C_SPARK_YELLOW = 0xFF2A

# --- Layout / tuning --------------------------------------------------------
var COLS = 10
var ROWS = 9
var CELLS = 90
var TILE = 6
var MAZE_X = 2
var MAZE_Y = 9

var EMPTY = 0
var BRICK = 1
var POWER = 2

# Directions: UP, RIGHT, DOWN, LEFT.
var DR = [-1, 0, 1, 0]
var DC = [0, 1, 0, -1]
var OPP = [2, 3, 0, 1]

var FUSE_MS = 1500
var FLAME_MS = 420
var BLAST = 2
var HERO_STEP_MS = 170
var ENEMY_STEP_MS = 230
var ENEMY_COUNT = 3
var BRICK_PCT = 56
var RESET_DESTROYED = 5
var RESET_DELAY_MS = 650
var ROUND_MAX_MS = 16000
var HIT_MS = 700

# --- Sprites ----------------------------------------------------------------
# Hero 6x6 as flat [dx, dy, w, h, color, ...] runs (transparent background).
var HERO_RLE = [
  2, 0, 2, 1, C_HERO_BLUE,
  1, 1, 4, 1, C_HERO_WHITE,
  0, 2, 1, 1, C_HERO_WHITE,
  1, 2, 1, 1, C_EYE,
  2, 2, 2, 1, C_HERO_WHITE,
  4, 2, 1, 1, C_EYE,
  5, 2, 1, 1, C_HERO_WHITE,
  1, 3, 4, 1, C_HERO_WHITE,
  0, 4, 1, 1, C_HERO_WHITE,
  1, 4, 4, 1, C_HERO_BLUE,
  5, 4, 1, 1, C_HERO_WHITE,
  1, 5, 1, 1, C_HERO_BLUE,
  4, 5, 1, 1, C_HERO_BLUE
]

# Balloon enemy body runs (rows 0..3) and lower row (row 4), drawn in a
# per-enemy tint; feet and eyes are added by draw_enemy().
var ENEMY_MAIN = [
  2, 0, 2, 1,
  1, 1, 4, 1,
  0, 2, 6, 2
]
var ENEMY_LOW = [
  1, 4, 4, 1
]

# --- Runtime state ----------------------------------------------------------
var grid = []
var flame = []
var bricks_count = 0
var bricks_destroyed = 0
var reset_at = 0
var round_start = 0

var bombs = []             # [r, c, explode_at_ms]

var hero = []              # [r, c, tr, tc, moving, move_start, last_dir]
var hero_think = 0
var hero_bomb_cd = 0

var enemies = []           # [r, c, tr, tc, moving, move_start, last_dir, hit_until]
var enemy_think = []

var bfs_par = []
var bfs_queue = []

var ENEMY_BODY_COLORS = [C_PINK, C_WHITE, C_PINK]
var ENEMY_DIM_COLORS = [C_PINK_DIM, C_WHITE_DIM, C_PINK_DIM]

var game_ms = 0
var last_ms = 0

# --- Small helpers ----------------------------------------------------------
def absi(v)
  if v < 0
    return -v
  end
  return v
end

def is_wall(r, c)
  if r < 0 || r >= ROWS || c < 0 || c >= COLS
    return true
  end
  if r == 0 || r == ROWS - 1 || c == 0 || c == COLS - 1
    return true
  end
  if (r % 2) == 0 && (c % 2) == 0
    return true
  end
  return false
end

def has_bomb_at(r, c)
  var i = 0
  while i < size(bombs)
    if bombs[i][0] == r && bombs[i][1] == c
      return true
    end
    i = i + 1
  end
  return false
end

def walkable(r, c, now)
  if is_wall(r, c)
    return false
  end
  var idx = r * COLS + c
  if grid[idx] == BRICK
    return false
  end
  if has_bomb_at(r, c)
    return false
  end
  if flame[idx] > now
    return false
  end
  return true
end

def has_adjacent_brick(r, c)
  var d = 0
  while d < 4
    var nr = r + DR[d]
    var nc = c + DC[d]
    if !is_wall(nr, nc)
      if grid[nr * COLS + nc] == BRICK
        return true
      end
    end
    d = d + 1
  end
  return false
end

def has_escape_neighbor(r, c, now)
  var d = 0
  while d < 4
    if walkable(r + DR[d], c + DC[d], now)
      return true
    end
    d = d + 1
  end
  return false
end

def count_powerups()
  var n = 0
  var i = 0
  while i < CELLS
    if grid[i] == POWER
      n = n + 1
    end
    i = i + 1
  end
  return n
end

# --- Brick layout generation / reset ---------------------------------------
def reachable(sr, sc, tr, tc)
  var i = 0
  while i < CELLS
    bfs_par[i] = -1
    i = i + 1
  end
  var start = sr * COLS + sc
  var goal = tr * COLS + tc
  var head = 0
  var tail = 1
  bfs_queue[0] = start
  bfs_par[start] = start
  while head < tail
    var cur = bfs_queue[head]
    head = head + 1
    if cur == goal
      return true
    end
    var cr = int(cur / COLS)
    var cc = cur % COLS
    var d = 0
    while d < 4
      var nr = cr + DR[d]
      var nc = cc + DC[d]
      if !is_wall(nr, nc)
        var ni = nr * COLS + nc
        if bfs_par[ni] == -1 && grid[ni] != BRICK
          bfs_par[ni] = cur
          bfs_queue[tail] = ni
          tail = tail + 1
        end
      end
      d = d + 1
    end
  end
  return false
end

# Carve a path through bricks (ignoring bricks) from hero to a safe cell.
def carve_to(sr, sc, tr, tc)
  var i = 0
  while i < CELLS
    bfs_par[i] = -1
    i = i + 1
  end
  var start = sr * COLS + sc
  var goal = tr * COLS + tc
  if start == goal
    return
  end
  var head = 0
  var tail = 1
  bfs_queue[0] = start
  bfs_par[start] = start
  while head < tail
    var cur = bfs_queue[head]
    head = head + 1
    if cur == goal
      break
    end
    var cr = int(cur / COLS)
    var cc = cur % COLS
    var d = 0
    while d < 4
      var nr = cr + DR[d]
      var nc = cc + DC[d]
      if !is_wall(nr, nc)
        var ni = nr * COLS + nc
        if bfs_par[ni] == -1
          bfs_par[ni] = cur
          bfs_queue[tail] = ni
          tail = tail + 1
        end
      end
      d = d + 1
    end
  end
  if bfs_par[goal] == -1
    return
  end
  var node = goal
  while node != start
    if grid[node] == BRICK
      grid[node] = EMPTY
    end
    node = bfs_par[node]
  end
end

def reset_bricks(now)
  # Snap any mid-step entities to their target cell before regenerating.
  hero[0] = hero[2]
  hero[1] = hero[3]
  hero[4] = 0

  var i = 0
  while i < ENEMY_COUNT
    var e = enemies[i]
    e[0] = e[2]
    e[1] = e[3]
    e[4] = 0
    e[7] = 0
    i = i + 1
  end

  bombs = []
  i = 0
  while i < CELLS
    grid[i] = EMPTY
    flame[i] = 0
    i = i + 1
  end

  bricks_count = 0
  bricks_destroyed = 0
  reset_at = 0
  round_start = now

  var hr = hero[0]
  var hc = hero[1]

  var r = 1
  while r < ROWS - 1
    var c = 1
    while c < COLS - 1
      if !is_wall(r, c)
        var safe = false
        if r == hr && c == hc
          safe = true
        elif absi(r - hr) + absi(c - hc) == 1
          safe = true
        end
        var j = 0
        while j < ENEMY_COUNT
          if enemies[j][0] == r && enemies[j][1] == c
            safe = true
          end
          j = j + 1
        end
        if !safe
          if cw_random(100) < BRICK_PCT
            grid[r * COLS + c] = BRICK
          end
        end
      end
      c = c + 1
    end
    r = r + 1
  end

  # Keep every enemy reachable from the hero by carving through bricks if a
  # random pocket isolated it.
  var j = 0
  while j < ENEMY_COUNT
    var er = enemies[j][0]
    var ec = enemies[j][1]
    if !reachable(hr, hc, er, ec)
      carve_to(hr, hc, er, ec)
    end
    j = j + 1
  end

  i = 0
  while i < CELLS
    if grid[i] == BRICK
      bricks_count = bricks_count + 1
    end
    i = i + 1
  end

  hero_think = now
  j = 0
  while j < ENEMY_COUNT
    enemy_think[j] = now
    j = j + 1
  end
end

# --- Explosions -------------------------------------------------------------
def ignite_cell(r, c, now)
  var idx = r * COLS + c
  flame[idx] = now + FLAME_MS
  if grid[idx] == BRICK
    grid[idx] = EMPTY
    bricks_count = bricks_count - 1
    bricks_destroyed = bricks_destroyed + 1
    if cw_random(100) < 16 && count_powerups() == 0
      grid[idx] = POWER
    end
    return true
  end
  return false
end

def explode(r, c, now)
  ignite_cell(r, c, now)
  var d = 0
  while d < 4
    var stop = false
    var step = 1
    while step <= BLAST && !stop
      var rr = r + DR[d] * step
      var cc = c + DC[d] * step
      if is_wall(rr, cc)
        stop = true
      else
        if ignite_cell(rr, cc, now)
          stop = true
        end
      end
      step = step + 1
    end
    d = d + 1
  end
  if reset_at == 0
    if bricks_destroyed >= RESET_DESTROYED || bricks_count <= 5
      reset_at = now + RESET_DELAY_MS
    end
  end
end

# --- Hero AI ----------------------------------------------------------------
def choose_random_dir(r, c, now, last)
  var cands = []
  var i = 0
  while i < 4
    if i != OPP[last]
      if walkable(r + DR[i], c + DC[i], now)
        cands.push(i)
      end
    end
    i = i + 1
  end
  if size(cands) == 0
    i = 0
    while i < 4
      if walkable(r + DR[i], c + DC[i], now)
        cands.push(i)
      end
      i = i + 1
    end
  end
  if size(cands) == 0
    return -1
  end
  return cands[cw_random(size(cands))]
end

def choose_flee_dir(r, c, now)
  var best = -1
  var best_score = -9999
  var last = hero[6]
  var i = 0
  while i < 4
    var nr = r + DR[i]
    var nc = c + DC[i]
    if walkable(nr, nc, now)
      var dist_min = 99
      var j = 0
      while j < size(bombs)
        var b = bombs[j]
        var dd = absi(nr - b[0]) + absi(nc - b[1])
        if dd < dist_min
          dist_min = dd
        end
        j = j + 1
      end
      var score = dist_min * 10 + cw_random(3)
      if i == OPP[last]
        score = score - 3
      end
      if score > best_score
        best_score = score
        best = i
      end
    end
    i = i + 1
  end
  return best
end

def bfs_dir_to_goal(sr, sc, now)
  var i = 0
  while i < CELLS
    bfs_par[i] = -1
    i = i + 1
  end
  var start = sr * COLS + sc
  var head = 0
  var tail = 1
  bfs_queue[0] = start
  bfs_par[start] = start
  while head < tail
    var cur = bfs_queue[head]
    head = head + 1
    var cr = int(cur / COLS)
    var cc = cur % COLS
    if cur != start
      var is_goal = false
      if grid[cur] == POWER
        is_goal = true
      else
        var k = 0
        while k < 4
          var nr2 = cr + DR[k]
          var nc2 = cc + DC[k]
          if !is_wall(nr2, nc2)
            if grid[nr2 * COLS + nc2] == BRICK
              is_goal = true
            end
          end
          k = k + 1
        end
      end
      if is_goal
        var node = cur
        while bfs_par[node] != start
          node = bfs_par[node]
        end
        var nr = int(node / COLS)
        var nc = node % COLS
        if nr < sr
          return 0
        elif nc > sc
          return 1
        elif nr > sr
          return 2
        elif nc < sc
          return 3
        end
        return -1
      end
    end
    var d = 0
    while d < 4
      var nr = cr + DR[d]
      var nc = cc + DC[d]
      if walkable(nr, nc, now)
        var ni = nr * COLS + nc
        if bfs_par[ni] == -1
          bfs_par[ni] = cur
          bfs_queue[tail] = ni
          tail = tail + 1
        end
      end
      d = d + 1
    end
  end
  return -1
end

def on_hero_arrive(now)
  var hr = hero[0]
  var hc = hero[1]
  var idx = hr * COLS + hc
  if grid[idx] == POWER
    grid[idx] = EMPTY
  end

  if size(bombs) == 0 && now >= hero_bomb_cd
    if has_adjacent_brick(hr, hc) && has_escape_neighbor(hr, hc, now)
      bombs.push([hr, hc, now + FUSE_MS])
      hero_bomb_cd = now + 500
    end
  end

  var d = -1
  if size(bombs) > 0
    d = choose_flee_dir(hr, hc, now)
  else
    d = bfs_dir_to_goal(hr, hc, now)
    if d < 0
      d = choose_random_dir(hr, hc, now, hero[6])
    end
  end

  if d >= 0
    hero[2] = hr + DR[d]
    hero[3] = hc + DC[d]
    hero[4] = 1
    hero[5] = now
    hero[6] = d
  else
    hero_think = now + 120
  end
end

def update_enemy(i, now)
  var e = enemies[i]
  if e[4] == 1
    if now - e[5] >= ENEMY_STEP_MS
      e[0] = e[2]
      e[1] = e[3]
      e[4] = 0
    end
  end
  if now < e[7]
    return
  end
  if e[4] == 0
    if now < enemy_think[i]
      return
    end
    var d = choose_random_dir(e[0], e[1], now, e[6])
    if d >= 0
      e[2] = e[0] + DR[d]
      e[3] = e[1] + DC[d]
      e[4] = 1
      e[5] = now
      e[6] = d
    else
      enemy_think[i] = now + 100
    end
  end
end

# --- Rendering --------------------------------------------------------------
def draw_colored_runs(x, y, data)
  var i = 0
  var n = size(data)
  while i < n
    cw_fill_rect(x + data[i], y + data[i + 1], data[i + 2], data[i + 3], data[i + 4])
    i = i + 5
  end
end


def draw_steel(x, y)
  cw_fill_rect(x, y, TILE, TILE, C_STEEL)
  cw_fill_rect(x, y, TILE, 1, C_STEEL_HI)
  cw_fill_rect(x, y + TILE - 1, TILE, 1, C_STEEL_LO)
  cw_fill_rect(x + TILE - 1, y, 1, TILE, C_STEEL_LO)
end

def draw_brick(x, y)
  cw_fill_rect(x, y, TILE, TILE, C_BRICK)
  cw_fill_rect(x, y, TILE, 1, C_BRICK_HI)
  cw_fill_rect(x, y + 2, TILE, 1, C_BRICK_DARK)
  cw_fill_rect(x + 1, y, 1, 2, C_BRICK_DARK)
  cw_fill_rect(x + 3, y + 3, 1, 3, C_BRICK_DARK)
end

def draw_powerup(x, y, now)
  var ph = int(now / 240) % 2
  var core = C_POWER_HI
  if ph == 1
    core = C_HERO_WHITE
  end
  cw_fill_rect(x + 2, y, 2, 1, C_POWER)
  cw_fill_rect(x + 1, y + 1, 4, 1, C_POWER)
  cw_fill_rect(x, y + 2, 6, 2, C_POWER)
  cw_fill_rect(x + 1, y + 4, 4, 1, C_POWER)
  cw_fill_rect(x + 2, y + 5, 2, 1, C_POWER)
  cw_fill_rect(x + 2, y + 2, 2, 2, core)
end

def draw_flame_cell(x, y, idx, now, remaining)
  if remaining <= 140
    cw_fill_rect(x + 1, y + 1, 4, 4, C_FIRE_RED)
    cw_fill_rect(x + 2, y + 2, 2, 2, C_FIRE_ORANGE)
    return
  end
  # Rounded outer red burst.
  cw_fill_rect(x + 1, y, 4, 1, C_FIRE_RED)
  cw_fill_rect(x, y + 1, 6, 4, C_FIRE_RED)
  cw_fill_rect(x + 1, y + 5, 4, 1, C_FIRE_RED)
  cw_fill_rect(x + 1, y + 1, 4, 4, C_FIRE_ORANGE)
  var ph = int((now + idx * 13) / 55) % 2
  if ph == 0
    cw_fill_rect(x + 2, y + 2, 2, 2, C_FIRE_WHITE)
  else
    cw_fill_rect(x + 2, y + 2, 2, 2, C_FIRE_YELLOW)
  end
end

def draw_bomb(x, y, now, explode_at)
  var left = explode_at - now
  # Round black body with a subtle blue-grey rim highlight.
  cw_fill_rect(x + 2, y + 1, 2, 1, C_BOMB_BLACK)
  cw_fill_rect(x + 1, y + 2, 4, 3, C_BOMB_BLACK)
  cw_fill_rect(x + 2, y + 5, 2, 1, C_BOMB_BLACK)
  cw_fill_rect(x + 1, y + 2, 1, 3, C_BOMB_RIM)
  cw_fill_rect(x + 4, y + 2, 1, 3, C_BOMB_RIM)
  cw_fill_rect(x + 2, y + 2, 1, 1, C_BOMB_HI)
  # Pulsing fuse spark speeds up as the fuse burns down.
  var rate = 95
  if left < 450
    rate = 55
  end
  var ph = int(now / rate) % 4
  var sc = C_SPARK_YELLOW
  if ph == 0
    sc = C_FIRE_WHITE
  elif ph == 1
    sc = C_SPARK_RED
  elif ph == 2
    sc = C_SPARK_YELLOW
  else
    sc = C_SPARK_RED
  end
  cw_fill_rect(x + 4, y, 1, 1, sc)
  if (ph % 2) == 0
    cw_fill_rect(x + 3, y, 1, 1, C_SPARK_YELLOW)
  end
end

def draw_enemy(x, y, ci, now, hit_until)
  var body = ENEMY_BODY_COLORS[ci]
  var dim = ENEMY_DIM_COLORS[ci]
  if now < hit_until
    if (int(now / 70) % 2) == 0
      body = C_HERO_WHITE
      dim = C_HERO_WHITE
    else
      body = C_FIRE_RED
      dim = C_FIRE_ORANGE
    end
  end
  cw_draw_rle(x, y, ENEMY_MAIN, body)
  cw_draw_rle(x, y, ENEMY_LOW, dim)
  cw_fill_rect(x + 1, y + 5, 1, 1, dim)
  cw_fill_rect(x + 4, y + 5, 1, 1, dim)
  cw_fill_rect(x + 2, y + 1, 1, 1, C_HERO_WHITE)
  cw_fill_rect(x + 1, y + 2, 1, 1, C_EYE)
  cw_fill_rect(x + 4, y + 2, 1, 1, C_EYE)
end

# Bold 5x7 arcade digits (2px vertical stems, solid bars).
var BM_DIGITS = [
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

def draw_bm_digit(x, y, d, col)
  var rows = BM_DIGITS[d]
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

def draw_bm_label_char(x, y, rows, col)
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

def draw_bomb_icon(x, y)
  # Small cartoon bomb (7x7 body) with fuse spark, right side of HUD.
  cw_fill_circle(x + 3, y + 3, 3, C_BOMB_RIM)
  cw_fill_circle(x + 3, y + 3, 2, C_BOMB_BLACK)
  cw_pixel(x + 2, y + 2, C_BOMB_HI)
  cw_pixel(x + 5, y, C_BOMB_HI)
  cw_pixel(x + 6, y - 1, C_SPARK_YELLOW)
  cw_pixel(x + 5, y - 1, C_SPARK_RED)
end

def draw_hud(now)
  cw_fill_rect(0, 0, 64, 9, C_HUD_BG)
  cw_fill_rect(0, 8, 64, 1, C_HUD_LINE)

  # Tiny "TIME" caption on the left.
  draw_bm_label_char(2, 2, [7, 2, 2, 2, 2], C_HUD_LABEL)   # T
  draw_bm_label_char(6, 2, [7, 2, 2, 2, 7], C_HUD_LABEL)   # I
  draw_bm_label_char(10, 2, [5, 7, 7, 5, 5], C_HUD_LABEL)  # M
  draw_bm_label_char(14, 2, [7, 4, 6, 4, 7], C_HUD_LABEL)  # E

  # Chunky arcade HH:MM centered between caption and bomb.
  var hh = cw_hour()
  var mm = cw_minute()
  draw_bm_digit(23, 1, int(hh / 10), C_HUD_TIME)
  draw_bm_digit(29, 1, hh % 10, C_HUD_TIME)
  var cc = C_HUD_LINE
  if (int(now / 500) % 2) == 0
    cc = C_HUD_TIME
  end
  cw_fill_rect(35, 2, 2, 2, cc)
  cw_fill_rect(35, 5, 2, 2, cc)
  draw_bm_digit(38, 1, int(mm / 10), C_HUD_TIME)
  draw_bm_digit(44, 1, mm % 10, C_HUD_TIME)

  draw_bomb_icon(55, 1)
end

def render(now)
  cw_clear(C_FLOOR_A)

  # Floor, walls, bricks, power-ups.
  var r = 0
  while r < ROWS
    var c = 0
    while c < COLS
      var x = MAZE_X + c * TILE
      var y = MAZE_Y + r * TILE
      if is_wall(r, c)
        draw_steel(x, y)
      else
        var idx = r * COLS + c
        if grid[idx] == BRICK
          draw_brick(x, y)
        else
          var fc = C_FLOOR_A
          if ((r + c) % 2) == 0
            fc = C_FLOOR_B
          end
          cw_fill_rect(x, y, TILE, TILE, fc)
          if grid[idx] == POWER
            draw_powerup(x, y, now)
          end
        end
      end
      c = c + 1
    end
    r = r + 1
  end

  # Flames.
  r = 0
  while r < ROWS
    var c = 0
    while c < COLS
      var idx = r * COLS + c
      var remaining = flame[idx] - now
      if remaining > 0
        var x = MAZE_X + c * TILE
        var y = MAZE_Y + r * TILE
        draw_flame_cell(x, y, idx, now, remaining)
      end
      c = c + 1
    end
    r = r + 1
  end

  # Bombs.
  var i = 0
  while i < size(bombs)
    var b = bombs[i]
    var bx = MAZE_X + b[1] * TILE
    var by = MAZE_Y + b[0] * TILE
    draw_bomb(bx, by, now, b[2])
    i = i + 1
  end

  # Enemies.
  i = 0
  while i < ENEMY_COUNT
    var e = enemies[i]
    var p = 1.0
    if e[4] == 1
      p = (now - e[5]) / ENEMY_STEP_MS
      if p > 1.0
        p = 1.0
      end
      if p < 0.0
        p = 0.0
      end
    end
    var ex = MAZE_X + int((e[1] + (e[3] - e[1]) * p) * TILE + 0.5)
    var ey = MAZE_Y + int((e[0] + (e[2] - e[0]) * p) * TILE + 0.5)
    draw_enemy(ex, ey, i, now, e[7])
    i = i + 1
  end

  # Hero.
  var hp = 1.0
  if hero[4] == 1
    hp = (now - hero[5]) / HERO_STEP_MS
    if hp > 1.0
      hp = 1.0
    end
    if hp < 0.0
      hp = 0.0
    end
  end
  var hx = MAZE_X + int((hero[1] + (hero[3] - hero[1]) * hp) * TILE + 0.5)
  var hy = MAZE_Y + int((hero[0] + (hero[2] - hero[0]) * hp) * TILE + 0.5)
  draw_colored_runs(hx, hy, HERO_RLE)

  # HUD clock bar on top.
  draw_hud(now)
end

# --- Script entry points ----------------------------------------------------
def setup()
  grid = []
  flame = []
  i = 0
  while i < CELLS
    grid.push(EMPTY)
    flame.push(0)
    i = i + 1
  end
  bfs_par = []
  bfs_queue = []
  i = 0
  while i < CELLS
    bfs_par.push(-1)
    bfs_queue.push(0)
    i = i + 1
  end

  hero = [1, 1, 1, 1, 0, 0, 0]
  enemies = [
    [1, 8, 1, 8, 0, 0, 0, 0],
    [7, 1, 7, 1, 0, 0, 0, 0],
    [7, 8, 7, 8, 0, 0, 0, 0]
  ]
  enemy_think = [0, 0, 0]

  game_ms = 0
  last_ms = cw_millis()
  reset_bricks(0)
  cw_clear(C_FLOOR_A)
end

def update()
  var raw = cw_millis()
  var dt = raw - last_ms
  if dt < 0 || dt > 200
    dt = 32
  end
  last_ms = raw
  game_ms = game_ms + dt
  var now = game_ms

  if reset_at > 0 && now >= reset_at
    reset_bricks(now)
  end
  if reset_at == 0 && now - round_start >= ROUND_MAX_MS
    reset_bricks(now)
  end

  # Bombs.
  var i = 0
  while i < size(bombs)
    var b = bombs[i]
    if now >= b[2]
      bombs.remove(i)
      explode(b[0], b[1], now)
    else
      i = i + 1
    end
  end

  # Hero movement / decisions.
  if hero[4] == 1
    if now - hero[5] >= HERO_STEP_MS
      hero[0] = hero[2]
      hero[1] = hero[3]
      hero[4] = 0
      on_hero_arrive(now)
    end
  else
    if now >= hero_think
      on_hero_arrive(now)
    end
  end

  # Enemy hit flash detection and movement.
  i = 0
  while i < ENEMY_COUNT
    var e = enemies[i]
    var hit_now = flame[e[0] * COLS + e[1]] > now
    if e[4] == 1 && flame[e[2] * COLS + e[3]] > now
      hit_now = true
    end
    if hit_now && now >= e[7]
      e[7] = now + HIT_MS
    end
    update_enemy(i, now)
    i = i + 1
  end

  render(now)
end
