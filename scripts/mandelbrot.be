# Mandelbrot zoom clockface in Berry.
# Requires the Clockwise script API: cw_* drawing helpers and time getters.
#
# A slowly oscillating zoom into a filament-rich Mandelbrot valley, drawn at
# half resolution (32x32 2x2-pixel blocks) so Berry stays responsive.  The
# iteration map is built once in setup() and rebuilt row-by-row over ~half a
# second at each minute rollover (zoom step).  Every frame only does a palette
# lookup per block, with the hues flowing continuously through a precomputed
# 128-entry interpolated LUT.  A compact dark label patch in the top-left
# corner carries a small size-1 HH:MM so the fractal dominates the frame.

import math
import string

var MAP_N = 32
var MAP_PIXELS = 1024
var MAX_ITER = 36
var PAL_SIZE = 128
var PAL_MASK = 127
var SMOOTH_K = 8.0
var INV_LN2 = 1.4426950408889634
var ROWS_PER_FRAME = 2

var ZOOM_STEP = 1.04
var ZOOM_HALF = 30
var ZOOM_PERIOD = 60
var CENTER_X = -0.1
var CENTER_Y = 0.9
var BASE_SCALE = 0.002

# Cyclic palette stops: deep space indigo -> teal -> seafoam -> gold ->
# coral -> plum, curated to keep the fractal lush without neon clipping.
var PAL_ANCHORS = [
  [0.00, 4, 6, 20],
  [0.10, 6, 16, 52],
  [0.22, 18, 52, 132],
  [0.34, 16, 116, 166],
  [0.46, 26, 174, 168],
  [0.56, 114, 214, 126],
  [0.66, 246, 208, 92],
  [0.76, 255, 138, 54],
  [0.86, 232, 72, 78],
  [0.94, 122, 40, 122],
  [1.00, 4, 6, 20],
]

var pal = []
var pal_edge = []
var edge_mask = []
var zoom_scales = []
var map_idx = []
var next_map = []
var interior_color = 0
var clock_bg = 0
var clock_color = 0
var pending = false
var pending_row = 0
var pending_scale = 0.0
var cur_minute = 0
var last_ms = 0


def build_palette()
  var out = []
  var seg = 0
  var last_seg = size(PAL_ANCHORS) - 2
  var i = 0
  while i < PAL_SIZE
    var t = i / 128.0
    while seg < last_seg && t >= PAL_ANCHORS[seg + 1][0]
      seg = seg + 1
    end
    var p0 = PAL_ANCHORS[seg]
    var p1 = PAL_ANCHORS[seg + 1]
    var span = p1[0] - p0[0]
    var f = 0.0
    if span > 0.0
      f = (t - p0[0]) / span
    end
    var r = int(p0[1] + (p1[1] - p0[1]) * f + 0.5)
    var g = int(p0[2] + (p1[2] - p0[2]) * f + 0.5)
    var b = int(p0[3] + (p1[3] - p0[3]) * f + 0.5)
    out.push(cw_rgb(r, g, b))
    i = i + 1
  end
  return out
end

def build_zoom_scales()
  var out = []
  var s = BASE_SCALE
  var d = 0
  while d <= ZOOM_HALF
    out.push(s)
    s = s / ZOOM_STEP
    d = d + 1
  end
  return out
end

def scale_for_minute(mid)
  var phase = mid % ZOOM_PERIOD
  var depth = phase
  if phase > ZOOM_HALF
    depth = ZOOM_PERIOD - phase
  end
  return zoom_scales[depth]
end

# Compute one 32-block row of the iteration map into dst.
# Escaped blocks store a smooth-coloring palette index (0..127);
# blocks still bounded at MAX_ITER store -1 (deep interior).
def compute_row(dst, row, cx0, cy0, scale)
  var cy = cy0 + (row - 15.5) * scale
  var cx = cx0 - 15.5 * scale
  var pos = row * MAP_N
  var col = 0
  while col < MAP_N
    var zx = 0.0
    var zy = 0.0
    var i = 0
    while i < MAX_ITER
      var zx2 = zx * zx
      var zy2 = zy * zy
      if zx2 + zy2 > 4.0
        break
      end
      zy = 2.0 * zx * zy + cy
      zx = zx2 - zy2 + cx
      i = i + 1
    end
    var idx = -1
    if i < MAX_ITER
      var r2 = zx * zx + zy * zy
      var mu = i + 1.0 - math.log(0.5 * math.log(r2)) * INV_LN2
      idx = int(mu * SMOOTH_K) & PAL_MASK
    end
    dst[pos] = idx
    pos = pos + 1
    cx = cx + scale
    col = col + 1
  end
end

def start_rebuild(mid)
  pending_scale = scale_for_minute(mid)
  pending_row = 0
  pending = true
end

def setup()
  pal = build_palette()
  zoom_scales = build_zoom_scales()
  interior_color = cw_rgb(3, 6, 20)
  clock_bg = cw_rgb(3, 7, 20)
  clock_color = cw_rgb(242, 230, 188)

  # Darkened outer palette + mask for a gentle vignette.
  pal_edge = []
  var pi = 0
  while pi < PAL_SIZE
    pal_edge.push(cw_lerp_color(pal[pi], cw_rgb(3, 6, 20), 0.38))
    pi = pi + 1
  end
  edge_mask = []
  var ey = 0
  while ey < 32
    var ex = 0
    while ex < 32
      var ddx = ex * 2 - 31
      var ddy = ey * 2 - 31
      if ddx * ddx + ddy * ddy > 361
        edge_mask.push(1)
      else
        edge_mask.push(0)
      end
      ex = ex + 1
    end
    ey = ey + 1
  end

  map_idx = []
  next_map = []
  var i = 0
  while i < MAP_PIXELS
    map_idx.push(0)
    next_map.push(0)
    i = i + 1
  end

  pending = false
  pending_row = 0
  cur_minute = cw_hour24() * 60 + cw_minute()
  var sc = scale_for_minute(cur_minute)
  var r = 0
  while r < MAP_N
    compute_row(map_idx, r, CENTER_X, CENTER_Y, sc)
    r = r + 1
  end

  last_ms = cw_millis()
  cw_clear(interior_color)
end

# Bold 5x7 digits for the chamfered fractal label plate.
def draw_clock(now)
  # Chamfered navy label plate (32x11, top-left) with a cool blue rim.
  var border = cw_rgb(56, 112, 170)
  cw_fill_rect(3, 1, 28, 1, clock_bg)
  cw_fill_rect(2, 2, 30, 1, clock_bg)
  cw_fill_rect(1, 3, 32, 7, clock_bg)
  cw_fill_rect(2, 10, 30, 1, clock_bg)
  cw_fill_rect(3, 11, 28, 1, clock_bg)
  cw_fill_rect(3, 1, 28, 1, border)
  cw_fill_rect(3, 11, 28, 1, border)
  cw_pixel(2, 2, border)
  cw_pixel(31, 2, border)
  cw_fill_rect(1, 3, 1, 7, border)
  cw_fill_rect(32, 3, 1, 7, border)
  cw_pixel(2, 10, border)
  cw_pixel(31, 10, border)

  var hh = cw_hour()
  var mm = cw_minute()
  var sh = cw_rgb(18, 40, 90)
  cw_digits("arcade", 4, 3, hh, 2, clock_color, sh)
  var ccol = cw_rgb(96, 84, 62)
  if (now % 1000) < 500
    ccol = clock_color
  end
  cw_fill_rect(16, 4, 2, 2, ccol)
  cw_fill_rect(16, 7, 2, 2, ccol)
  cw_digits("arcade", 19, 3, mm, 2, clock_color, sh)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 2000 || dt < 0
    dt = 33
  end
  last_ms = now

  var mid = cw_hour24() * 60 + cw_minute()
  if mid != cur_minute
    cur_minute = mid
    start_rebuild(mid)
  end

  # Spread the zoom-step recompute across frames: two 32-point rows per frame
  # finishes the 32-row map in ~16 frames (~0.5 s) without a visible stall.
  if pending
    var rows_done = 0
    while rows_done < ROWS_PER_FRAME && pending_row < MAP_N
      compute_row(next_map, pending_row, CENTER_X, CENTER_Y, pending_scale)
      pending_row = pending_row + 1
      rows_done = rows_done + 1
    end
    if pending_row >= MAP_N
      var tmp = map_idx
      map_idx = next_map
      next_map = tmp
      pending = false
    end
  end

  var phase = int(now / 140) & PAL_MASK
  var pos = 0
  var y = 0
  while y < 64
    var x = 0
    while x < 64
      var mi = map_idx[pos]
      var col = interior_color
      if mi >= 0
        var ci = (mi + phase) & PAL_MASK
        if edge_mask[pos] != 0
          col = pal_edge[ci]
        else
          col = pal[ci]
        end
      end
      cw_fill_rect(x, y, 2, 2, col)
      pos = pos + 1
      x = x + 2
    end
    y = y + 2
  end

  draw_clock(now)
end
