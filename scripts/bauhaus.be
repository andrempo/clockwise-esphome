# Bauhaus geometric clockface in Berry.
# Requires the Clockwise script API: cw_* drawing helpers and time getters.
#
# Small geometric 7-segment numerals sit in a compact placard block while bold
# Bauhaus blocks and circles fill the frame and rearrange every minute
# (animated morph). The palette rotates by hour through six curated schemes.
# Seconds are shown by a 60-second progress bar with a travelling square marker
# and a small jumping beat block in the top-right corner. Decorative bottom
# band sits in y>=54 so the notification overlay does not cover the time.

var DIGIT_MASKS = [
  119,  # 0: top, UL, UR, LL, LR, bottom
  36,   # 1: UR, LR
  93,   # 2: top, UR, mid, LL, bottom
  109,  # 3: top, UR, mid, LR, bottom
  46,   # 4: UL, UR, mid, LR
  107,  # 5: top, UL, mid, LR, bottom
  123,  # 6: top, UL, mid, LL, LR, bottom
  37,   # 7: top, UR, LR
  127,  # 8: all
  111,  # 9: top, UL, UR, mid, LR, bottom
]

# Segment rectangles relative to a compact 6x12 digit box:
# [x, y, w, h], indices match the mask bits above.
var SEG_RECTS = [
  [1, 0, 4, 2],
  [0, 1, 2, 5],
  [4, 1, 2, 5],
  [1, 5, 4, 2],
  [0, 6, 2, 5],
  [4, 6, 2, 5],
  [1, 10, 4, 2],
]

var DIGIT_X = [3, 10, 23, 30]
var DIGIT_Y = 4

# Palette indices
var PL_BG = 0
var PL_FG = 1
var PL_FG2 = 2
var PL_C1 = 3
var PL_C2 = 4
var PL_C3 = 5
var PL_DIM = 6

# Shapes per layout: 7 slots, each [x, y, w, h, color_slot].
# Slots 0,2,3,5 are rectangles; slots 1,4,6 are circles (w == h == diameter;
# circle spans x..x+w and y..y+h around center x+w/2, y+h/2).
# Bands: slot 0 top strip (y 0..4); slots 1..4 middle band (y 32..50);
# slots 5..6 bottom decorative band (y 55..63).
var layouts = []
var palettes = []

var last_sec = -1
var sec_tick_ms = 0

def rgb(r, g, b)
  return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)
end

def lerp_color(c1, c2, t)
  if t < 0.0
    t = 0.0
  elif t > 1.0
    t = 1.0
  end
  var r1 = (c1 >> 11) & 0x1F
  var g1 = (c1 >> 5) & 0x3F
  var b1 = c1 & 0x1F
  var r2 = (c2 >> 11) & 0x1F
  var g2 = (c2 >> 5) & 0x3F
  var b2 = c2 & 0x1F
  var r = r1 + int((r2 - r1) * t)
  var g = g1 + int((g2 - g1) * t)
  var b = b1 + int((b2 - b1) * t)
  return (r << 11) | (g << 5) | b
end

def make_palette(bg, fg, fg2, c1, c2, c3)
  return [bg, fg, fg2, c1, c2, c3, lerp_color(bg, fg, 0.24)]
end

def slot_color(pal, slot)
  if slot == 0
    return pal[PL_C1]
  elif slot == 1
    return pal[PL_C2]
  elif slot == 2
    return pal[PL_C3]
  else
    return pal[PL_FG]
  end
end

def draw_digit(x, y, digit, col)
  var mask = DIGIT_MASKS[digit]
  var i = 0
  while i < 7
    if ((mask >> i) & 1) != 0
      var r = SEG_RECTS[i]
      cw_fill_rect(x + r[0], y + r[1], r[2], r[3], col)
    end
    i = i + 1
  end
end

def setup()
  last_sec = cw_second()
  sec_tick_ms = cw_millis()

  # Six curated Bauhaus palettes: bg, hour digits, minute digits, c1, c2, c3
  palettes = [
    make_palette(rgb(240, 234, 214), rgb(26, 24, 22), rgb(28, 72, 160),
                 rgb(214, 48, 36), rgb(32, 76, 168), rgb(244, 190, 36)),
    make_palette(rgb(18, 18, 22), rgb(242, 236, 220), rgb(246, 194, 44),
                 rgb(224, 56, 44), rgb(52, 98, 200), rgb(246, 194, 44)),
    make_palette(rgb(22, 48, 116), rgb(244, 238, 220), rgb(248, 198, 48),
                 rgb(248, 198, 48), rgb(232, 70, 54), rgb(244, 238, 220)),
    make_palette(rgb(246, 230, 206), rgb(32, 26, 24), rgb(14, 104, 110),
                 rgb(230, 104, 42), rgb(20, 132, 136), rgb(44, 38, 40)),
    make_palette(rgb(20, 48, 48), rgb(244, 232, 208), rgb(242, 188, 54),
                 rgb(242, 188, 54), rgb(236, 112, 76), rgb(244, 232, 208)),
    make_palette(rgb(228, 230, 234), rgb(20, 22, 26), rgb(204, 40, 36),
                 rgb(204, 40, 36), rgb(34, 68, 168), rgb(64, 70, 80)),
  ]

  layouts = [
    # L0: blue top band, red circle left, yellow block, dark circle right
    [
      [0, 0, 44, 12, 1],
      [0, 14, 22, 22, 0],
      [24, 10, 38, 24, 2],
      [26, 36, 14, 14, 0],
      [42, 34, 20, 20, 3],
      [0, 55, 46, 9, 2],
      [52, 55, 8, 8, 0],
    ],
    # L1: circle right, blue vertical block left, offset bottom band
    [
      [12, 0, 52, 8, 2],
      [42, 10, 22, 22, 0],
      [2, 12, 22, 38, 1],
      [22, 22, 16, 16, 0],
      [24, 38, 14, 14, 2],
      [16, 55, 48, 9, 0],
      [2, 55, 8, 8, 1],
    ],
    # L2: red block center, yellow vertical block right, blue circle left
    [
      [0, 0, 64, 7, 1],
      [2, 12, 14, 14, 3],
      [16, 10, 30, 30, 0],
      [46, 8, 18, 40, 2],
      [4, 30, 14, 14, 1],
      [0, 55, 48, 9, 1],
      [54, 55, 8, 8, 2],
    ],
    # L3: stacked red/blue blocks center, circles left and right
    [
      [0, 0, 64, 6, 2],
      [2, 12, 16, 16, 1],
      [20, 12, 26, 14, 0],
      [20, 28, 26, 21, 1],
      [46, 30, 14, 14, 0],
      [10, 55, 44, 9, 3],
      [54, 55, 8, 8, 0],
    ],
    # L4: dark center block with yellow circle focal point
    [
      [0, 0, 64, 7, 1],
      [2, 14, 14, 14, 0],
      [18, 10, 30, 40, 3],
      [46, 18, 18, 18, 1],
      [26, 20, 14, 14, 2],
      [0, 55, 44, 9, 0],
      [52, 55, 8, 8, 2],
    ],
    # L5: two big circles, yellow block, blue square
    [
      [0, 0, 64, 7, 2],
      [2, 12, 18, 18, 1],
      [22, 10, 18, 32, 2],
      [42, 12, 18, 18, 0],
      [44, 32, 16, 16, 1],
      [20, 55, 44, 9, 0],
      [2, 55, 8, 8, 3],
    ],
  ]
  cw_clear(palettes[0][PL_BG])
end

def update()
  var now = cw_millis()
  var s = cw_second()
  if s != last_sec
    last_sec = s
    sec_tick_ms = now
  end

  # Minute-change morph: animate during the first 650 ms of second 0.
  var t = 1.0
  if s == 0
    var elapsed = now - sec_tick_ms
    if elapsed < 0
      elapsed = 0
    end
    if elapsed < 650
      t = elapsed / 650.0
      t = t * t * (3.0 - 2.0 * t)
    end
  end

  var h = cw_hour()
  var h24 = cw_hour24()
  var m = cw_minute()
  var pal = palettes[h24 % 6]
  var bg = pal[PL_BG]
  var fg = pal[PL_FG]
  var c1 = pal[PL_C1]
  var c2 = pal[PL_C2]
  var dim = pal[PL_DIM]

  cw_clear(bg)

  # Background composition: morph between previous and current minute layouts.
  var mi = h24 * 60 + m
  var v = mi % 6
  var cur = layouts[v]
  var prev = layouts[(v + 5) % 6]
  var i = 0
  while i < 7
    var a = prev[i]
    var b = cur[i]
    var x = int(a[0] + (b[0] - a[0]) * t)
    var y = int(a[1] + (b[1] - a[1]) * t)
    var w = int(a[2] + (b[2] - a[2]) * t)
    var hh = int(a[3] + (b[3] - a[3]) * t)
    var col = slot_color(pal, b[4])
    if i == 1 || i == 4 || i == 6
      var r = int(w / 2)
      if r > 0
        cw_fill_circle(x + r, y + r, r, col)
      end
    else
      if w > 0 && hh > 0
        cw_fill_rect(x, y, w, hh, col)
      end
    end
    i = i + 1
  end

  # Small placard block carrying the time, integrated as a geometric tile.
  cw_fill_rect(2, 3, 35, 14, fg)
  draw_digit(DIGIT_X[0], DIGIT_Y, int(h / 10), bg)
  draw_digit(DIGIT_X[1], DIGIT_Y, h % 10, bg)
  draw_digit(DIGIT_X[2], DIGIT_Y, int(m / 10), bg)
  draw_digit(DIGIT_X[3], DIGIT_Y, m % 10, bg)
  cw_fill_rect(18, DIGIT_Y + 3, 2, 2, bg)
  cw_fill_rect(18, DIGIT_Y + 8, 2, 2, bg)

  # Seconds beat block: jumps left/right once per second in the top-right.
  var bx = 48
  if s % 2 != 0
    bx = 57
  end
  cw_fill_rect(bx, 2, 4, 4, c1)

  # Seconds progress bar: 60 one-pixel steps plus a moving 3x3 marker.
  cw_fill_rect(2, 52, 60, 1, dim)
  if s > 0
    cw_fill_rect(2, 52, s, 1, c2)
  end
  cw_fill_rect(1 + s, 51, 3, 3, c1)
end
