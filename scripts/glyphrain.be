# Matrix digital rain clockface in Berry.
# Requires the Clockwise script API: cw_* drawing helpers and time getters.
#
# Falling 3x5 glyph columns with bright heads, green phosphor tails and
# per-column depth (near/mid/far) for parallax. Small muted-green clock in the
# bottom-left corner blends into the rain instead of covering it.

import string

var PITCH_X = 4          # 3px glyph + 1px gap
var CELL_H = 6           # 5px glyph + 1px gap
var PITCH_Y = 6
var GLYPH_COUNT = 23

# 3x5 bitmap glyphs, 3 bits per row (bit2 = left pixel). Hex digits 0-F plus
# a few data-symbol patterns for a code-rain look.
var GLYPH_MASKS = [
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
  [7, 4, 4, 4, 7],  # C
  [6, 5, 5, 5, 6],  # D
  [7, 4, 6, 4, 7],  # E
  [7, 4, 6, 4, 4],  # F
  [5, 7, 5, 7, 5],  # symbol mesh
  [2, 7, 2, 2, 7],  # symbol anchor
  [7, 2, 4, 2, 7],  # symbol diamond
  [1, 1, 7, 4, 4],  # symbol z
  [4, 4, 7, 1, 1],  # symbol s
  [2, 2, 7, 2, 2],  # symbol cross
  [0, 2, 0, 2, 0],  # colon
]

var glyph_runs = []
var palettes = []
var head_colors = []

var col_head = []
var col_len = []
var col_speed = []
var col_acc = []
var col_depth = []
var col_glyphs = []

var col_count = 16
var rain_rows = 8
var last_ms = 0
var rng = 1

def rgb(r, g, b)
  return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
end

def rnd(maxv)
  rng = (rng * 1103515245 + 12345) & 0x7fffffff
  return (rng >> 8) % maxv
end

# Convert a 3x5 bitmap into horizontal fill-rect runs [dx, dy, w, ...].
def build_glyph_runs(masks)
  var runs = []
  var row = 0
  while row < 5
    var m = masks[row]
    var dx = 0
    while dx < 3
      if ((m >> (2 - dx)) & 1) != 0
        var w = 1
        while dx + w < 3 && (((m >> (2 - dx - w)) & 1) != 0)
          w = w + 1
        end
        runs.push(dx)
        runs.push(row)
        runs.push(w)
        dx = dx + w
      else
        dx = dx + 1
      end
    end
    row = row + 1
  end
  return runs
end

# Green phosphor gradient: index 0 = brightest (near head), 6 = dimmest tail.
def make_palette(scale)
  var levels = [255, 224, 190, 156, 126, 100, 80]
  var pal = []
  var i = 0
  while i < size(levels)
    var g = int(levels[i] * scale)
    pal.push(rgb(0, g, 0))
    i = i + 1
  end
  return pal
end

def reset_column(x, initial)
  var depth = rnd(3)
  var len = 3 + rnd(6)  # 3..8 cells
  col_depth[x] = depth
  col_len[x] = len
  if depth == 0
    col_speed[x] = 80 + rnd(80)
  elif depth == 1
    col_speed[x] = 115 + rnd(110)
  else
    col_speed[x] = 155 + rnd(140)
  end
  col_acc[x] = 0.0
  if initial
    col_head[x] = rnd(rain_rows + len) - len
  else
    col_head[x] = -(1 + rnd(9))
  end
  var g = []
  var i = 0
  while i < len
    g.push(rnd(GLYPH_COUNT))
    i = i + 1
  end
  col_glyphs[x] = g
end

def setup()
  rng = (cw_millis() & 0x7fffffff) | 1
  glyph_runs = []
  var gi = 0
  while gi < size(GLYPH_MASKS)
    glyph_runs.push(build_glyph_runs(GLYPH_MASKS[gi]))
    gi = gi + 1
  end
  palettes = [make_palette(1.0), make_palette(0.88), make_palette(0.76)]
  head_colors = [0xFFFF, 0xFFFF, rgb(190, 255, 190)]

  col_count = cw_width() / PITCH_X
  rain_rows = cw_height() / PITCH_Y
  col_head = []
  col_len = []
  col_speed = []
  col_acc = []
  col_depth = []
  col_glyphs = []
  var x = 0
  while x < col_count
    col_head.push(0)
    col_len.push(3)
    col_speed.push(100)
    col_acc.push(0.0)
    col_depth.push(0)
    col_glyphs.push([])
    x = x + 1
  end
  x = 0
  while x < col_count
    reset_column(x, true)
    x = x + 1
  end
  last_ms = cw_millis()
  cw_clear(0x0000)
end

def draw_glyph(x, y, glyph, color)
  var runs = glyph_runs[glyph]
  var i = 0
  var n = size(runs)
  while i < n
    cw_fill_rect(x + runs[i], y + runs[i + 1], runs[i + 2], 1, color)
    i = i + 3
  end
end

def draw_column(x)
  var head = col_head[x]
  var len = col_len[x]
  var depth = col_depth[x]
  var g = col_glyphs[x]
  var pal = palettes[depth]
  var gx = x * PITCH_X
  var denom = len - 2
  if denom < 1
    denom = 1
  end
  var age = 0
  while age < len
    var row = head - age
    if row < 0
      break
    end
    if row < rain_rows
      var color = head_colors[depth]
      if age > 0
        var idx = ((age - 1) * 6) / denom
        if idx > 6
          idx = 6
        end
        color = pal[idx]
      end
      draw_glyph(gx, row * PITCH_Y, g[age], color)
    end
    age = age + 1
  end
end

def draw_clock()
  # 3x5 glyph clock in the bottom-left corner, same size as the rain glyphs.
  var tx = 2
  var ty = cw_height() - 6
  var col = rgb(80, 230, 130)
  var hh = cw_hour()
  var mm = cw_minute()
  draw_glyph(tx, ty, hh / 10, col)
  draw_glyph(tx + PITCH_X, ty, hh % 10, col)
  if (cw_millis() % 1000) < 500
    draw_glyph(tx + PITCH_X * 2, ty, GLYPH_COUNT - 1, col)
  end
  draw_glyph(tx + PITCH_X * 3, ty, mm / 10, col)
  draw_glyph(tx + PITCH_X * 4, ty, mm % 10, col)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  cw_clear(0x0000)

  var x = 0
  while x < col_count
    # Advance the column using real division so slow/far columns keep moving
    # (integer ms / speed_ms truncated to 0 and froze columns off-screen).
    var adv = col_acc[x] + dt / real(col_speed[x])
    if adv >= 1.0
      var steps = int(adv)
      col_acc[x] = adv - steps
      var g = col_glyphs[x]
      var s = 0
      while s < steps
        col_head[x] = col_head[x] + 1
        g.insert(0, rnd(GLYPH_COUNT))
        s = s + 1
      end
      while size(g) > col_len[x]
        g.pop()
      end
      if col_head[x] - col_len[x] + 1 >= rain_rows
        reset_column(x, false)
      end
    else
      col_acc[x] = adv
    end

    var g2 = col_glyphs[x]
    if size(g2) > 0
      # Shimmer: random glyph changes and a restlessly mutating head.
      if rnd(100) < 12
        g2[rnd(size(g2))] = rnd(GLYPH_COUNT)
      end
      if rnd(100) < 20
        g2[0] = rnd(GLYPH_COUNT)
      end
    end
    draw_column(x)
    x = x + 1
  end

  draw_clock()
end
