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



def make_palette(bg, fg, fg2, c1, c2, c3)
  return [bg, fg, fg2, c1, c2, c3, cw_lerp_color(bg, fg, 0.24)]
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
    make_palette(cw_rgb(240, 234, 214), cw_rgb(26, 24, 22), cw_rgb(28, 72, 160),
                 cw_rgb(214, 48, 36), cw_rgb(32, 76, 168), cw_rgb(244, 190, 36)),
    make_palette(cw_rgb(18, 18, 22), cw_rgb(242, 236, 220), cw_rgb(246, 194, 44),
                 cw_rgb(224, 56, 44), cw_rgb(52, 98, 200), cw_rgb(246, 194, 44)),
    make_palette(cw_rgb(22, 48, 116), cw_rgb(244, 238, 220), cw_rgb(248, 198, 48),
                 cw_rgb(248, 198, 48), cw_rgb(232, 70, 54), cw_rgb(244, 238, 220)),
    make_palette(cw_rgb(246, 230, 206), cw_rgb(32, 26, 24), cw_rgb(14, 104, 110),
                 cw_rgb(230, 104, 42), cw_rgb(20, 132, 136), cw_rgb(44, 38, 40)),
    make_palette(cw_rgb(20, 48, 48), cw_rgb(244, 232, 208), cw_rgb(242, 188, 54),
                 cw_rgb(242, 188, 54), cw_rgb(236, 112, 76), cw_rgb(244, 232, 208)),
    make_palette(cw_rgb(228, 230, 234), cw_rgb(20, 22, 26), cw_rgb(204, 40, 36),
                 cw_rgb(204, 40, 36), cw_rgb(34, 68, 168), cw_rgb(64, 70, 80)),
  ]

  layouts = [
    # L0: thin top band, blue disc upper-right, red block left,
    #     yellow ledge + dark focal disc, short bottom bar + red dot.
    [
      [0, 0, 64, 5, 1],
      [43, 8, 16, 16, 1],
      [6, 21, 24, 27, 0],
      [32, 22, 26, 14, 2],
      [35, 33, 17, 17, 3],
      [8, 55, 34, 8, 2],
      [50, 53, 10, 10, 0],
    ],
    # L1: alternating vertical counterpoint with a lower-left dark disc.
    [
      [0, 0, 64, 4, 0],
      [44, 7, 16, 16, 2],
      [42, 24, 18, 24, 1],
      [6, 22, 26, 13, 0],
      [8, 36, 20, 20, 3],
      [10, 55, 32, 8, 0],
      [50, 53, 10, 10, 1],
    ],
    # L2: low horizontal bars against an upright dark block.
    [
      [0, 0, 64, 5, 2],
      [46, 9, 14, 14, 1],
      [4, 21, 30, 12, 0],
      [38, 22, 22, 20, 3],
      [20, 33, 18, 18, 2],
      [6, 55, 36, 8, 1],
      [48, 53, 10, 10, 2],
    ],
    # L3: large circle-and-block balance with red heartbeat circle.
    [
      [0, 0, 64, 4, 1],
      [42, 8, 16, 16, 3],
      [6, 21, 26, 15, 2],
      [38, 24, 20, 26, 1],
      [14, 34, 20, 20, 0],
      [4, 55, 32, 8, 0],
      [46, 53, 11, 11, 1],
    ],
    # L4: airy asymmetric array with a yellow slab and ink block.
    [
      [0, 0, 64, 5, 0],
      [46, 8, 14, 14, 1],
      [4, 21, 34, 11, 2],
      [30, 34, 26, 16, 3],
      [6, 34, 18, 18, 1],
      [12, 55, 28, 8, 2],
      [48, 53, 10, 10, 0],
    ],
    # L5: rhythmic staggered blocks with a floating ink accent.
    [
      [0, 0, 64, 5, 1],
      [45, 8, 16, 16, 0],
      [8, 21, 22, 28, 3],
      [34, 24, 24, 12, 2],
      [26, 35, 16, 16, 1],
      [6, 55, 34, 8, 2],
      [48, 53, 10, 10, 3],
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

  # Small placard block carrying the time, integrated as a geometric tile:
  # padded cream/ink tile with an offset color block (Bauhaus print shadow).
  cw_fill_rect(3, 4, 37, 16, c1)
  cw_fill_rect(1, 2, 37, 16, fg)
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
