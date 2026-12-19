# Conway's Game of Life clockface ("Relógio Vivo") in Berry.
#
# A 32x32 toroidal cellular automaton rendered as 2x2-pixel blocks across the
# 64x64 matrix. Generations advance on a fixed wall-clock cadence (~8/sec),
# independent of the 30 fps update loop. Cells are colored by age through a
# precomputed RGB565 palette: newborns are bright mint/white, survivors fade
# through cyan and blue into deep purple. An opaque top panel keeps a large
# size-2 HH:MM legible while the simulation keeps evolving behind it.
#
# Anti-extinction logic watches population and activity and re-seeds classic
# patterns (R-pentomino, pulsar, gliders) in the visible area below the clock
# whenever the grid goes quiet, static or sparse.

import string

var GW = 32
var GH = 32
var CELLS = 1024
var AGE_MAX = 24
var GEN_MS = 125          # ~8 generations per second

var MIN_POP = 24          # below this, re-seed immediately
var QUIET_POP = 40        # below this, count quiet generations
var QUIET_LIMIT = 20      # ~2.5 s of sparse/static life -> re-seed
var STATIC_LIMIT = 16     # ~2 s with zero changes -> re-seed
var REFRESH_GENS = 360    # after ~45 s, refresh if population is low
var REFRESH_POP = 140

var CLOCK_H = 18

# Visible grid rows start here (cell rows 0..8 sit under the clock panel).
var SEED_Y_MIN = 10
var SEED_Y_MAX = 23

# Classic Life patterns ('X' = live cell).
var GLIDER_ROWS = [
  ".X.",
  "..X",
  "XXX",
]
var RPENT_ROWS = [
  ".XX",
  "XX.",
  ".X.",
]
var PULSAR_ROWS = [
  "..XXX...XXX..",
  ".............",
  "X....X.X....X",
  "X....X.X....X",
  "X....X.X....X",
  "..XXX...XXX..",
  ".............",
  "..XXX...XXX..",
  "X....X.X....X",
  "X....X.X....X",
  "X....X.X....X",
  ".............",
  "..XXX...XXX..",
]

# Cyclic-looking age anchors: [age index 0..23, r, g, b].
var AGE_ANCHORS = [
  [0, 255, 252, 232],   # newborn: near-white warm
  [2, 150, 255, 150],   # young: bright mint
  [5, 40, 225, 205],    # cyan
  [9, 30, 160, 245],    # azure blue
  [14, 65, 85, 235],    # blue-violet
  [19, 120, 55, 190],   # purple
  [23, 42, 18, 90],     # old: deep dim indigo
]

var pal = []
var cells = []
var next_cells = []
var ages = []
var next_ages = []

var LEFT = []
var RIGHT = []
var ROW_UP = []
var ROW_DN = []

var bg_color = 0
var clock_bg = 0
var clock_border = 0
var clock_color = 0

var last_ms = 0
var gen_acc = 0
var pop = 0
var static_gens = 0
var quiet_gens = 0
var gens_since_inject = 0
var inject_count = 0

def rgb(r, g, b)
  return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
end

def build_palette()
  var out = []
  var seg = 0
  var last_seg = size(AGE_ANCHORS) - 2
  var i = 0
  while i < AGE_MAX
    while seg < last_seg && i >= AGE_ANCHORS[seg + 1][0]
      seg = seg + 1
    end
    var p0 = AGE_ANCHORS[seg]
    var p1 = AGE_ANCHORS[seg + 1]
    var span = p1[0] - p0[0]
    var f = 0.0
    if span > 0
      f = (i - p0[0]) / span
    end
    var r = int(p0[1] + (p1[1] - p0[1]) * f + 0.5)
    var g = int(p0[2] + (p1[2] - p0[2]) * f + 0.5)
    var b = int(p0[3] + (p1[3] - p0[3]) * f + 0.5)
    out.push(rgb(r, g, b))
    i = i + 1
  end
  return out
end

def build_wrap_tables()
  LEFT = []
  RIGHT = []
  ROW_UP = []
  ROW_DN = []
  var i = 0
  while i < GW
    LEFT.push((i + GW - 1) % GW)
    RIGHT.push((i + 1) % GW)
    ROW_UP.push(((i + GH - 1) % GH) * GW)
    ROW_DN.push(((i + 1) % GH) * GW)
    i = i + 1
  end
end

def new_grid()
  var g = []
  var i = 0
  while i < CELLS
    g.push(0)
    i = i + 1
  end
  return g
end

def count_pop()
  var p = 0
  var i = 0
  while i < CELLS
    if cells[i] != 0
      p = p + 1
    end
    i = i + 1
  end
  return p
end

# Place a row-encoded pattern at cell (ox, oy), optionally mirrored.
def place_pattern(rows, ox, oy, flipx, flipy)
  var h = size(rows)
  var r = 0
  while r < h
    var row = rows[r]
    var w = size(row)
    var ry = r
    if flipy
      ry = h - 1 - r
    end
    var c = 0
    while c < w
      if row[c] == "X"
        var cx = c
        if flipx
          cx = w - 1 - c
        end
        var yy = oy + ry
        var xx = ox + cx
        if xx >= 0 && xx < GW && yy >= 0 && yy < GH
          var idx = yy * GW + xx
          cells[idx] = 1
          ages[idx] = 1
        end
      end
      c = c + 1
    end
    r = r + 1
  end
end

def clear_grid()
  var i = 0
  while i < CELLS
    cells[i] = 0
    ages[i] = 0
    i = i + 1
  end
end

# Re-seed classic patterns below the clock panel. Variants cycle so the face
# never settles into the same tiny oscillator for long.
def inject_patterns()
  # Give patterns room when the grid has almost died out.
  if pop < QUIET_POP
    clear_grid()
  end

  var variant = inject_count % 3
  if variant == 0
    # R-pentomino (chaotic) plus a pair of gliders.
    place_pattern(RPENT_ROWS, cw_random(GW - 3), SEED_Y_MIN + cw_random(SEED_Y_MAX - SEED_Y_MIN), cw_random(2) == 1, cw_random(2) == 1)
    var g = 0
    while g < 2
      place_pattern(GLIDER_ROWS, cw_random(GW - 3), SEED_Y_MIN + cw_random(SEED_Y_MAX - SEED_Y_MIN), cw_random(2) == 1, cw_random(2) == 1)
      g = g + 1
    end
  elif variant == 1
    # Pulsar (48 cells, period 3) with two gliders passing through.
    place_pattern(PULSAR_ROWS, cw_random(GW - 13), SEED_Y_MIN + cw_random(5), cw_random(2) == 1, cw_random(2) == 1)
    var p = 0
    while p < 2
      place_pattern(GLIDER_ROWS, cw_random(GW - 3), SEED_Y_MIN + cw_random(SEED_Y_MAX - SEED_Y_MIN), cw_random(2) == 1, cw_random(2) == 1)
      p = p + 1
    end
  else
    # R-pentomino with a random glider swarm.
    place_pattern(RPENT_ROWS, cw_random(GW - 3), SEED_Y_MIN + cw_random(SEED_Y_MAX - SEED_Y_MIN), cw_random(2) == 1, cw_random(2) == 1)
    var n = 2 + cw_random(2)
    var k = 0
    while k < n
      place_pattern(GLIDER_ROWS, cw_random(GW - 3), SEED_Y_MIN + cw_random(SEED_Y_MAX - SEED_Y_MIN), cw_random(2) == 1, cw_random(2) == 1)
      k = k + 1
    end
  end

  inject_count = inject_count + 1
  pop = count_pop()
  static_gens = 0
  quiet_gens = 0
  gens_since_inject = 0
end

def seed_initial_soup()
  clear_grid()
  # ~30% random soup with varied initial ages for a rich first frame.
  var i = 0
  var density = 0
  while i < CELLS
    density = cw_random(10)
    if density < 3
      cells[i] = 1
      ages[i] = 1 + cw_random(8)
    else
      cells[i] = 0
      ages[i] = 0
    end
    i = i + 1
  end
  pop = count_pop()
  static_gens = 0
  quiet_gens = 0
  gens_since_inject = 0
  inject_count = 0
end

# Advance one generation of Conway's Game of Life with toroidal wrapping.
def step_generation()
  var y = 0
  var new_pop = 0
  var changes = 0
  while y < GH
    var row = y * GW
    var up = ROW_UP[y]
    var dn = ROW_DN[y]
    var x = 0
    while x < GW
      var lx = LEFT[x]
      var rx = RIGHT[x]
      var n = cells[up + lx] + cells[up + x] + cells[up + rx] + cells[row + lx] + cells[row + rx] + cells[dn + lx] + cells[dn + x] + cells[dn + rx]
      var idx = row + x
      var cur = cells[idx]
      var alive = 0
      if cur != 0
        if n == 2 || n == 3
          alive = 1
          var a = ages[idx] + 1
          if a > AGE_MAX
            a = AGE_MAX
          end
          next_ages[idx] = a
        else
          next_ages[idx] = 0
        end
      else
        if n == 3
          alive = 1
          next_ages[idx] = 1
        else
          next_ages[idx] = 0
        end
      end
      next_cells[idx] = alive
      if alive != cur
        changes = changes + 1
      end
      new_pop = new_pop + alive
      x = x + 1
    end
    y = y + 1
  end

  var tmp = cells
  cells = next_cells
  next_cells = tmp
  tmp = ages
  ages = next_ages
  next_ages = tmp

  pop = new_pop
  if changes == 0
    static_gens = static_gens + 1
  else
    static_gens = 0
  end

  if pop < QUIET_POP || changes < 2
    quiet_gens = quiet_gens + 1
  else
    quiet_gens = 0
  end

  gens_since_inject = gens_since_inject + 1

  if pop < MIN_POP || static_gens >= STATIC_LIMIT || quiet_gens >= QUIET_LIMIT
    inject_patterns()
  elif gens_since_inject >= REFRESH_GENS
    if pop < REFRESH_POP
      inject_patterns()
    else
      gens_since_inject = 0
    end
  end
end

def draw_grid()
  var y = 9          # rows 0..8 are covered by the opaque clock panel
  while y < GH
    var base = y * GW
    var x = 0
    while x < GW
      var idx = base + x
      if cells[idx] != 0
        var ai = ages[idx] - 1
        if ai < 0
          ai = 0
        elif ai >= AGE_MAX
          ai = AGE_MAX - 1
        end
        var col = pal[ai]
        var run = 1
        while x + run < GW
          var nidx = idx + run
          if cells[nidx] != 0
            var nai = ages[nidx] - 1
            if nai < 0
              nai = 0
            elif nai >= AGE_MAX
              nai = AGE_MAX - 1
            end
            if pal[nai] == col
              run = run + 1
            else
              break
            end
          else
            break
          end
        end
        cw_fill_rect(x * 2, y * 2, run * 2, 2, col)
        x = x + run
      else
        x = x + 1
      end
    end
    y = y + 1
  end
end

# 5x7 bold digits rendered as 2x2 Life-cell blocks (2px strokes).
var LIFE_DIGITS = [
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

def draw_life_digit(x, y, d, col, shadow)
  var rows = LIFE_DIGITS[d]
  var r = 0
  while r < 7
    var bits = rows[r]
    var c = 0
    while c < 5
      if ((bits >> (4 - c)) & 1) != 0
        cw_fill_rect(x + c * 2 + 1, y + r * 2 + 1, 2, 2, shadow)
      end
      c = c + 1
    end
    r = r + 1
  end
  r = 0
  while r < 7
    var bits = rows[r]
    var c = 0
    while c < 5
      if ((bits >> (4 - c)) & 1) != 0
        cw_fill_rect(x + c * 2, y + r * 2, 2, 2, col)
      end
      c = c + 1
    end
    r = r + 1
  end
end

def draw_clock(now)
  cw_fill_rect(0, 0, 64, CLOCK_H, clock_bg)
  cw_frame_rect(0, 0, 64, CLOCK_H, clock_border)
  var col = cw_rgb(238, 255, 242)
  var sh = cw_rgb(36, 150, 200)
  var hh = cw_hour()
  var mm = cw_minute()
  draw_life_digit(5, 2, int(hh / 10), col, sh)
  draw_life_digit(17, 2, hh % 10, col, sh)
  if (now % 1000) < 500
    cw_fill_rect(30, 4, 4, 4, col)
    cw_fill_rect(30, 10, 4, 4, col)
  else
    cw_fill_rect(30, 4, 4, 4, cw_rgb(42, 52, 96))
    cw_fill_rect(30, 10, 4, 4, cw_rgb(42, 52, 96))
  end
  draw_life_digit(37, 2, int(mm / 10), col, sh)
  draw_life_digit(49, 2, mm % 10, col, sh)
end

def setup()
  pal = build_palette()
  build_wrap_tables()

  cells = new_grid()
  next_cells = new_grid()
  ages = new_grid()
  next_ages = new_grid()

  bg_color = rgb(2, 4, 12)
  clock_bg = rgb(6, 9, 22)
  clock_border = rgb(36, 84, 150)
  clock_color = rgb(240, 250, 255)

  seed_initial_soup()

  last_ms = cw_millis()
  gen_acc = 0
  cw_clear(bg_color)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  gen_acc = gen_acc + dt
  var steps = 0
  while gen_acc >= GEN_MS && steps < 4
    gen_acc = gen_acc - GEN_MS
    step_generation()
    steps = steps + 1
  end
  if gen_acc > GEN_MS * 2
    gen_acc = 0
  end

  cw_clear(bg_color)
  draw_grid()
  draw_clock(now)
end
