# Procedural landscape House clockface (port of the legacy C++ cw-cf-house).
#
# A small house sits on a lakeside hill under a gradient sky that blends
# through night / sunrise / day / sunset palettes. Includes animated clouds,
# twinkling stars, sun/moon arcs, water ripples, drifting duck, birds,
# shooting stars, rain and dawn mist. Clock HUD bottom-right (5x7 font).

import string

# ============================================================
# Palette data: [night, sunrise, day, sunset]
# ============================================================
var SKY_TOP = [
  [6, 8, 30], [88, 124, 184], [91, 155, 213], [62, 68, 128]
]
var SKY_BOT = [
  [15, 20, 50], [232, 164, 106], [143, 200, 240], [210, 110, 62]
]
var MTN_REAR = [
  [31, 22, 55], [84, 42, 88], [68, 78, 110], [60, 40, 52]
]
var MTN_FRONT = [
  [18, 18, 42], [56, 32, 68], [42, 52, 72], [32, 30, 54]
]
var WATER_PALETTE = [
  [8, 12, 35], [44, 72, 118], [27, 94, 155], [28, 46, 78]
]
var GRASS_PALETTE = [
  [8, 20, 8], [28, 76, 32], [46, 122, 50], [24, 68, 26]
]
var LEAVES_PALETTE = [
  [12, 30, 12], [28, 80, 30], [38, 110, 42], [24, 62, 24]
]
var PATH_PALETTE = [
  [24, 16, 0], [118, 86, 22], [196, 154, 26], [132, 78, 20]
]
var TREE_PALETTE = [
  [24, 0, 0], [52, 64, 12], [62, 92, 18], [42, 52, 12]
]
var FENCE_PALETTE = [
  [16, 0, 0], [42, 54, 12], [62, 92, 18], [34, 48, 12]
]
var FLOWER_PALETTE = [
  [110, 118, 110], [186, 118, 186], [220, 118, 220], [166, 76, 110]
]

var STAR_X = [3, 11, 18, 25, 33, 40, 48, 55, 8, 15, 28, 37]
var STAR_Y = [2, 6, 3, 8, 4, 7, 2, 5, 11, 13, 10, 15]

# ============================================================
# Mutable animation / state
# ============================================================
var last_ms = 0
var cloud1_x = 0.0
var cloud2_x = 30.0
var last_ripple_update = 0
var ripple_offset = 0

var bird_x = -6.0
var bird_y = 8.0
var last_bird_time = 0
var bird_active = false

var duck_x = -4.0
var duck_bob_phase = 0
var last_duck_time = 0
var duck_dir = 1
var duck_pause = false
var duck_pause_until = 0

var star_active = false
var star_x = 0.0
var star_y = 0.0
var star_start = 0

var rain_active = false
var rain_start = 0
var last_rain_time = 0

# Precomputed static geometry (flat [x, y, w, ...] span lists)
var REAR_SPANS = []
var FRONT_SPANS = []
var WATER_BAY_SPANS = []
var SHORE_SPANS = []
var CLIFF_SPANS = []
var ROOF_A_SPANS = []
var ROOF_B_SPANS = []
var PATH_SPANS = []
var FG_PINE_D = []
var FG_PINE_M = []
var PINES = []
var GRASS_FLECKS = []

var BIRD_COLOR = 0
var STAR_TAIL_COLOR = 0

# ============================================================
# Small helpers
# ============================================================

def interpolate_color(c1, c2, t)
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

def get_time_weights(time)
  var w0 = 0.0
  var w1 = 0.0
  var w2 = 0.0
  var w3 = 0.0
  if time < 5.0
    w0 = 1.0
  elif time < 7.0
    var t = (time - 5.0) / 2.0
    w0 = 1.0 - t
    w1 = t
  elif time < 9.0
    var t = (time - 7.0) / 2.0
    w1 = 1.0 - t
    w2 = t
  elif time < 16.0
    w2 = 1.0
  elif time < 18.0
    var t = (time - 16.0) / 2.0
    w2 = 1.0 - t
    w3 = t
  elif time < 20.0
    w3 = 1.0
  elif time < 22.0
    var t = (time - 20.0) / 2.0
    w3 = 1.0 - t
    w0 = t
  else
    w0 = 1.0
  end
  return [w0, w1, w2, w3]
end

def compute_sky_palette(w)
  var tr = w[0] * SKY_TOP[0][0] + w[1] * SKY_TOP[1][0] + w[2] * SKY_TOP[2][0] + w[3] * SKY_TOP[3][0]
  var tg = w[0] * SKY_TOP[0][1] + w[1] * SKY_TOP[1][1] + w[2] * SKY_TOP[2][1] + w[3] * SKY_TOP[3][1]
  var tb = w[0] * SKY_TOP[0][2] + w[1] * SKY_TOP[1][2] + w[2] * SKY_TOP[2][2] + w[3] * SKY_TOP[3][2]
  var br = w[0] * SKY_BOT[0][0] + w[1] * SKY_BOT[1][0] + w[2] * SKY_BOT[2][0] + w[3] * SKY_BOT[3][0]
  var bg = w[0] * SKY_BOT[0][1] + w[1] * SKY_BOT[1][1] + w[2] * SKY_BOT[2][1] + w[3] * SKY_BOT[3][1]
  var bb = w[0] * SKY_BOT[0][2] + w[1] * SKY_BOT[1][2] + w[2] * SKY_BOT[2][2] + w[3] * SKY_BOT[3][2]
  return [int(tr), int(tg), int(tb), int(br), int(bg), int(bb)]
end

def blend_scene(pal, w)
  var r = w[0] * pal[0][0] + w[1] * pal[1][0] + w[2] * pal[2][0] + w[3] * pal[3][0]
  var g = w[0] * pal[0][1] + w[1] * pal[1][1] + w[2] * pal[2][1] + w[3] * pal[3][1]
  var b = w[0] * pal[0][2] + w[1] * pal[1][2] + w[2] * pal[2][2] + w[3] * pal[3][2]
  return cw_rgb(int(r), int(g), int(b))
end

def get_sky_color(hour, minute)
  var w = get_time_weights(hour + minute / 60.0)
  var p = compute_sky_palette(w)
  return cw_rgb(p[3], p[4], p[5])
end

# ============================================================
# Precomputed triangle rasterization
# ============================================================
def point_in_tri(px, py, x0, y0, x1, y1, x2, y2)
  var d0 = (px - x0) * (y1 - y0) - (py - y0) * (x1 - x0)
  var d1 = (px - x1) * (y2 - y1) - (py - y1) * (x2 - x1)
  var d2 = (px - x2) * (y0 - y2) - (py - y2) * (x0 - x2)
  var neg = (d0 < 0) || (d1 < 0) || (d2 < 0)
  var pos = (d0 > 0) || (d1 > 0) || (d2 > 0)
  return !(neg && pos)
end

def add_rect_spans(dest, rx, ry, rw, rh)
  var y = ry
  while y < ry + rh
    dest.push(rx)
    dest.push(y)
    dest.push(rw)
    y = y + 1
  end
end

def add_tri_spans(dest, x0, y0, x1, y1, x2, y2)
  var ymin = y0
  if y1 < ymin
    ymin = y1
  end
  if y2 < ymin
    ymin = y2
  end
  var ymax = y0
  if y1 > ymax
    ymax = y1
  end
  if y2 > ymax
    ymax = y2
  end
  var xmin = x0
  if x1 < xmin
    xmin = x1
  end
  if x2 < xmin
    xmin = x2
  end
  var xmax = x0
  if x1 > xmax
    xmax = x1
  end
  if x2 > xmax
    xmax = x2
  end

  var y = ymin
  while y <= ymax
    var span_x0 = -1
    var span_x1 = -1
    var x = xmin
    while x <= xmax
      if point_in_tri(x, y, x0, y0, x1, y1, x2, y2)
        if span_x0 < 0
          span_x0 = x
        end
        span_x1 = x
      end
      x = x + 1
    end
    if span_x0 >= 0
      dest.push(span_x0)
      dest.push(y)
      dest.push(span_x1 - span_x0 + 1)
    end
    y = y + 1
  end
end

def draw_spans(spans, color)
  var i = 0
  var n = size(spans)
  while i < n
    cw_fill_rect(spans[i], spans[i + 1], spans[i + 2], 1, color)
    i = i + 3
  end
end

def append_grass_flecks(out, x0, y0, x1, y1)
  var seed = 20260803.0
  var x = x0
  while x <= x1
    var y = y0
    while y <= y1
      seed = seed * 1664525.0 + 1013904223.0
      seed = seed - int(seed / 4294967296.0) * 4294967296.0
      if int(seed / 16777216.0) < 10
        seed = seed * 1664525.0 + 1013904223.0
        seed = seed - int(seed / 4294967296.0) * 4294967296.0
        out.push(x)
        out.push(y)
        out.push(int(seed / 16777216.0) % 2)
      end
      y = y + 1
    end
    x = x + 1
  end
end

def add_pine_spans(p)
  var cx = p[0]
  var base_y = p[1]
  var h = p[1] - p[2]
  var half = int(h * 4 / 10)
  if half < 2
    half = 2
  end
  add_tri_spans(p[3], cx - half, base_y, cx, p[2], cx + half, base_y)
  add_tri_spans(p[4], cx - half + 1, base_y - 2, cx, p[2] + 2, cx + half - 1, base_y - 2)
end

def build_geometry()
  # Mountains
  add_tri_spans(REAR_SPANS, 22, 20, 10, 28, 30, 28)
  add_tri_spans(REAR_SPANS, 38, 16, 22, 20, 46, 28)
  add_tri_spans(REAR_SPANS, 56, 19, 38, 16, 64, 28)
  add_tri_spans(REAR_SPANS, 30, 23, 30, 28, 38, 28)
  add_tri_spans(REAR_SPANS, 46, 28, 38, 16, 56, 19)
  add_tri_spans(FRONT_SPANS, 14, 22, 0, 28, 34, 28)
  add_tri_spans(FRONT_SPANS, 50, 20, 38, 28, 64, 28)

  # Water micro-bays
  add_tri_spans(WATER_BAY_SPANS, 7, 29, 9, 29, 8, 31)
  add_tri_spans(WATER_BAY_SPANS, 19, 30, 21, 30, 20, 32)
  add_tri_spans(WATER_BAY_SPANS, 33, 31, 35, 31, 34, 33)

  # Shore cliffs & grass slope
  add_tri_spans(CLIFF_SPANS, 45, 40, 48, 40, 46, 44)
  add_tri_spans(CLIFF_SPANS, 49, 40, 52, 40, 50, 44)
  add_tri_spans(CLIFF_SPANS, 53, 40, 56, 40, 55, 44)
  add_tri_spans(SHORE_SPANS, 32, 48, 44, 30, 44, 44)
  add_tri_spans(SHORE_SPANS, 41, 33, 44, 33, 44, 37)
  add_tri_spans(SHORE_SPANS, 44, 44, 32, 48, 44, 48)

  # House roof
  add_tri_spans(ROOF_A_SPANS, 53, 28, 45, 34, 61, 34)
  add_tri_spans(ROOF_B_SPANS, 53, 28, 57, 34, 61, 34)

  # Path (rectangles + two triangles, same color)
  add_rect_spans(PATH_SPANS, 17, 60, 12, 4)
  add_rect_spans(PATH_SPANS, 18, 56, 10, 4)
  add_rect_spans(PATH_SPANS, 19, 52, 8, 4)
  add_rect_spans(PATH_SPANS, 21, 48, 6, 4)
  add_tri_spans(PATH_SPANS, 22, 48, 30, 48, 38, 44)
  add_tri_spans(PATH_SPANS, 30, 48, 38, 44, 48, 43)

  # Foreground pine
  add_tri_spans(FG_PINE_D, 0, 48, 6, 31, 12, 48)
  add_tri_spans(FG_PINE_M, 1, 46, 6, 33, 11, 46)

  # Pines behind house: [cx, baseY, tipY, darkSpans, midSpans]
  PINES = []
  var p
  p = [46, 28, 18, [], []]; add_pine_spans(p)
  PINES.push(p)
  p = [52, 28, 15, [], []]; add_pine_spans(p)
  PINES.push(p)
  p = [57, 28, 18, [], []]; add_pine_spans(p)
  PINES.push(p)
  p = [62, 28, 20, [], []]; add_pine_spans(p)
  PINES.push(p)
  p = [45, 30, 22, [], []]; add_pine_spans(p)
  PINES.push(p)

  # Grass flecks
  GRASS_FLECKS = []
  append_grass_flecks(GRASS_FLECKS, 0, 48, 63, 63)
  append_grass_flecks(GRASS_FLECKS, 45, 26, 63, 39)
end

# ============================================================
# Sky, sun/moon, clouds
# ============================================================
def draw_sky(sky_color, hour)
  var weights = get_time_weights(real(hour))
  var pal = compute_sky_palette(weights)

  var y = 0
  while y < 25
    var t = y / 24.0
    var r = int(pal[0] + (pal[3] - pal[0]) * t)
    var g = int(pal[1] + (pal[4] - pal[1]) * t)
    var b = int(pal[2] + (pal[5] - pal[2]) * t)
    cw_fill_rect(0, y, 64, 1, cw_rgb(r, g, b))
    y = y + 1
  end

  cw_fill_rect(0, 25, 64, 3, sky_color)
  cw_fill_rect(0, 26, 64, 3, interpolate_color(sky_color, 0xFFFF, 0.12))

  var night_weight = weights[0]
  if night_weight > 0.3
    var now = cw_millis()
    var i = 0
    while i < 12
      var divisor = 500 + (i * 73) % 300
      var offset = (i * 127) % 500
      var on = ((now + offset) / divisor) % 2 == 0
      var bright = int(night_weight * 35)
      if on
        bright = int(night_weight * 255)
      end
      cw_pixel(STAR_X[i], STAR_Y[i], cw_rgb(bright, bright, bright))
      i = i + 1
    end
  end
end

def compute_sun_state(time)
  var op = 0.0
  if time >= 7.0 && time <= 17.0
    op = 1.0
  elif time >= 5.0 && time < 7.0
    op = (time - 5.0) / 2.0
  elif time > 17.0 && time <= 19.0
    op = (19.0 - time) / 2.0
  end
  var opacity = int(255.0 * op)
  var progress = (time - 6.0) / 12.0
  if progress < 0.0
    progress = 0.0
  end
  if progress > 1.0
    progress = 1.0
  end
  var sx = int(8.0 + progress * 48.0)
  var sy = int(20.0 - 14.0 * 4.0 * progress * (1.0 - progress))
  return [sx, sy, opacity]
end

def draw_sun_moon(hour, minute)
  var time = hour + minute / 60.0
  var sun = compute_sun_state(time)
  var sun_x = sun[0]
  var sun_y = sun[1]
  var sun_op = sun[2]
  if sun_op > 25
    var bright = sun_op
    cw_circle(sun_x, sun_y, 4, cw_rgb(int(bright * 0.55), int(bright * 0.45), int(bright * 0.2)))
    cw_fill_circle(sun_x, sun_y, 4, cw_rgb(int(bright * 0.8), int(bright * 0.65), int(bright * 0.3)))
    cw_fill_circle(sun_x, sun_y, 2, cw_rgb(bright, int(bright * 0.95), int(bright * 0.55)))
  end

  var moon_op = 0.0
  if time >= 21.0 || time <= 4.0
    moon_op = 1.0
  elif time >= 19.0 && time < 21.0
    moon_op = (time - 19.0) / 2.0
  elif time > 4.0 && time <= 6.0
    moon_op = (6.0 - time) / 2.0
  end

  if moon_op > 0.1
    var moon_time = time
    if moon_time < 12.0
      moon_time = moon_time + 24.0
    end
    var progress = (moon_time - 20.0) / 10.0
    if progress < 0.0
      progress = 0.0
    end
    if progress > 1.0
      progress = 1.0
    end
    var moon_x = int(10.0 + progress * 44.0)
    var moon_y = int(18.0 - 10.0 * 4.0 * progress * (1.0 - progress))
    var moon_bright = int(200 * moon_op)
    var moon_color = cw_rgb(moon_bright, moon_bright, int(moon_bright * 1.05))
    cw_fill_circle(moon_x, moon_y, 4, moon_color)

    var pal = compute_sky_palette(get_time_weights(time))
    var sr = int((pal[0] + pal[3]) / 2)
    var sg = int((pal[1] + pal[4]) / 2)
    var sb = int((pal[2] + pal[5]) / 2)
    cw_fill_circle(moon_x + 2, moon_y - 1, 3, cw_rgb(sr, sg, sb))
  end
end

def draw_clouds(hour, dt)
  cloud1_x = cloud1_x + 0.00075 * dt
  cloud2_x = cloud2_x + 0.000375 * dt
  if cloud1_x >= 64.0
    cloud1_x = -15.0
  end
  if cloud2_x >= 64.0
    cloud2_x = -20.0
  end

  var cloud1_color = 0xFFFF
  var cloud2_color = 0xDEF7
  if hour >= 20 || hour < 5
    cloud1_color = 0x8A9A
    cloud2_color = 0x7B8C
  elif hour >= 5 && hour < 8
    cloud1_color = 0xD6BA
    cloud2_color = 0xCE79
  elif hour >= 17 && hour < 20
    cloud1_color = 0xFF5B
    cloud2_color = 0xE6DA
  end

  var c1 = int(cloud1_x)
  cw_fill_circle(c1, 8, 3, cloud1_color)
  cw_fill_circle(c1 + 4, 7, 4, cloud1_color)
  cw_fill_circle(c1 + 7, 8, 3, cloud1_color)

  var c2 = int(cloud2_x)
  cw_fill_circle(c2, 14, 2, cloud2_color)
  cw_fill_circle(c2 + 3, 13, 3, cloud2_color)
  cw_fill_circle(c2 + 6, 14, 2, cloud2_color)
end

# ============================================================
# Mountains, water, foreground
# ============================================================
def draw_mountains(mtn_rear, mtn_front)
  cw_fill_rect(0, 23, 64, 7, mtn_rear)
  draw_spans(REAR_SPANS, mtn_rear)
  cw_fill_rect(25, 22, 3, 1, mtn_rear)
  cw_fill_rect(42, 22, 3, 1, mtn_rear)
  var rock = interpolate_color(mtn_rear, 0x0000, 0.15)
  cw_pixel(24, 22, rock)
  cw_pixel(25, 22, rock)
  cw_pixel(40, 20, rock)
  cw_pixel(41, 20, rock)

  var snow = 0xEF5D
  var snow_shadow = 0xAD55
  cw_pixel(37, 17, snow)
  cw_pixel(38, 18, snow)
  cw_pixel(39, 18, snow)
  cw_pixel(39, 19, snow)
  cw_pixel(40, 20, snow)
  cw_pixel(41, 21, snow)
  cw_pixel(38, 19, snow_shadow)
  cw_pixel(40, 20, snow_shadow)
  # Note: the C++ source draws snow at (40,20) and then shadow at (40,20)
  cw_pixel(39, 17, mtn_rear)
  cw_pixel(40, 17, mtn_rear)
  cw_pixel(40, 18, mtn_rear)

  draw_spans(FRONT_SPANS, mtn_front)
end

def draw_water(water_color, sky_bot, sun_x, sun_op, grass_color)
  var runs_x = [0, 8, 14, 20, 28, 34]
  var runs_w = [8, 6, 6, 8, 6, 11]
  var runs_wl = [28, 30, 27, 29, 30, 28]
  var i = 0
  while i < 6
    var x0 = runs_x[i]
    var len = runs_w[i]
    var wl = runs_wl[i]
    cw_fill_rect(x0, wl, len, 48 - wl, water_color)
    cw_fill_rect(x0, wl, len, 1, interpolate_color(water_color, 0x0000, 0.35))
    cw_fill_rect(x0, wl + 1, len, 3, interpolate_color(water_color, sky_bot, 0.30))
    cw_fill_rect(x0, wl + 4, len, 3, water_color)
    cw_fill_rect(x0, wl + 7, len, 4, interpolate_color(water_color, 0x0000, 0.15))
    cw_fill_rect(x0, wl + 11, len, 4, interpolate_color(water_color, 0x0000, 0.25))
    cw_fill_rect(x0, wl + 15, len, 47 - (wl + 15) + 1, interpolate_color(water_color, 0x0000, 0.30))
    i = i + 1
  end

  draw_spans(WATER_BAY_SPANS, grass_color)

  var bank = interpolate_color(water_color, 0x0000, 0.45)
  cw_pixel(2, 47, bank)
  cw_pixel(8, 48, bank)
  cw_pixel(14, 47, bank)
  cw_pixel(20, 48, bank)
  cw_pixel(26, 47, bank)
  cw_pixel(32, 48, bank)

  if sun_op > 38 && sun_x >= 5 && sun_x <= 40
    var drift = ripple_offset % 3 - 1
    var bright = sun_op
    var shimmer = cw_rgb(int(bright * 0.9), int(bright * 0.8), int(bright * 0.4))
    var cx = sun_x + drift
    cw_fill_rect(cx - 3, 29, 6, 1, shimmer)
    cw_fill_rect(cx - 2, 31, 4, 1, shimmer)
    cw_fill_rect(cx - 1, 33, 3, 1, shimmer)
    cw_fill_rect(cx - 1, 35, 2, 1, shimmer)
    cw_pixel(cx + 1, 37, shimmer)
    cw_pixel(cx - 1, 38, shimmer)
  end
end

def draw_foreground(grass_color, path_color, tree_color, leaves_color, fence_color, flower_color, light_on)
  cw_fill_rect(45, 26, 19, 22, grass_color)

  var reed = interpolate_color(grass_color, 0x0000, 0.32)
  cw_fill_rect(32, 30, 1, 2, reed)
  cw_fill_rect(34, 31, 1, 2, reed)
  cw_pixel(33, 29, grass_color)

  draw_spans(CLIFF_SPANS, 0x4208)
  cw_pixel(47, 43, 0x4208)
  cw_pixel(51, 43, 0x4208)
  cw_pixel(55, 43, 0x4208)

  draw_spans(SHORE_SPANS, grass_color)

  cw_fill_rect(0, 48, 64, 16, grass_color)

  var grass_light = interpolate_color(grass_color, 0xFFFF, 0.18)
  var grass_dark = interpolate_color(grass_color, 0x0000, 0.30)
  var i = 0
  var fn = size(GRASS_FLECKS)
  while i < fn
    if GRASS_FLECKS[i + 2] == 1
      cw_pixel(GRASS_FLECKS[i], GRASS_FLECKS[i + 1], grass_light)
    else
      cw_pixel(GRASS_FLECKS[i], GRASS_FLECKS[i + 1], grass_dark)
    end
    i = i + 3
  end

  var pine_d = 0x0220
  var pine_m = 0x0320
  var pine_h = 0x0440
  var pi = 0
  var pn = size(PINES)
  while pi < pn
    var p = PINES[pi]
    draw_spans(p[3], pine_d)
    draw_spans(p[4], pine_m)
    cw_pixel(p[0], p[2] + 1, pine_h)
    cw_fill_rect(p[0], p[1], 1, 3, 0x4208)
    pi = pi + 1
  end

  # House walls
  cw_fill_rect(47, 34, 12, 9, 0xE73C)
  cw_fill_rect(57, 34, 2, 9, 0x9CD3)
  cw_fill_rect(58, 34, 1, 9, 0x8430)
  draw_spans(ROOF_A_SPANS, 0x890A)
  draw_spans(ROOF_B_SPANS, 0x50A2)

  # Door
  cw_fill_rect(50, 38, 4, 5, 0x4A42)
  cw_fill_rect(51, 39, 2, 4, 0x5AEB)
  cw_pixel(52, 41, 0xD69A)

  # Window
  cw_fill_rect(55, 36, 3, 2, 0x4208)
  cw_fill_rect(55, 36, 3, 2, interpolate_color(0x4208, 0xE8C9, 0.1))
  var win_fill = 0x4208
  if light_on
    win_fill = 0xE6D2
  end
  cw_fill_rect(55, 36, 3, 2, win_fill)
  cw_fill_rect(56, 37, 1, 1, 0x4208)
  cw_fill_rect(56, 36, 1, 2, 0x4208)
  cw_pixel(56, 36, 0xFFC0)

  cw_fill_rect(47, 42, 12, 1, 0x5AEB)

  # Fence
  var fence_light = interpolate_color(fence_color, 0xFFFF, 0.18)
  var fence_dark = interpolate_color(fence_color, 0x0000, 0.22)
  cw_fill_rect(10, 49, 1, 6, fence_color)
  cw_fill_rect(15, 49, 1, 6, fence_color)
  cw_fill_rect(20, 49, 1, 6, fence_color)
  cw_pixel(10, 49, fence_light)
  cw_pixel(15, 49, fence_light)
  cw_pixel(20, 49, fence_light)
  cw_pixel(10, 54, fence_dark)
  cw_pixel(15, 54, fence_dark)
  cw_pixel(20, 54, fence_dark)
  cw_fill_rect(8, 51, 13, 1, fence_color)
  cw_fill_rect(8, 54, 13, 1, fence_color)
  cw_pixel(8, 51, fence_light)
  cw_pixel(8, 54, fence_light)

  # Path
  draw_spans(PATH_SPANS, path_color)
  var path_edge = cw_rgb(122, 106, 58)
  cw_pixel(17, 60, path_edge)
  cw_pixel(28, 60, path_edge)
  cw_pixel(18, 56, path_edge)
  cw_pixel(27, 57, path_edge)
  cw_pixel(19, 52, path_edge)
  cw_pixel(26, 53, path_edge)
  cw_pixel(21, 48, path_edge)
  cw_pixel(26, 49, path_edge)
  cw_fill_rect(48, 43, 3, 1, path_edge)

  var peb_dark = interpolate_color(path_color, 0x0000, 0.35)
  var peb_light = interpolate_color(path_color, 0xFFFF, 0.18)
  var px = [19, 21, 24, 20, 22, 25, 21, 23, 26, 32, 36, 41]
  var py = [62, 60, 61, 58, 55, 54, 52, 50, 48, 47, 45, 44]
  var j = 0
  while j < 12
    if j % 2 == 1
      cw_pixel(px[j], py[j], peb_light)
    else
      cw_pixel(px[j], py[j], peb_dark)
    end
    j = j + 1
  end

  # Foreground pine
  cw_fill_rect(5, 40, 3, 12, tree_color)
  cw_fill_rect(6, 42, 1, 8, interpolate_color(tree_color, 0x0000, 0.20))
  cw_pixel(5, 40, interpolate_color(tree_color, 0xFFFF, 0.18))
  draw_spans(FG_PINE_D, pine_d)
  draw_spans(FG_PINE_M, pine_m)
  cw_pixel(6, 32, pine_h)
  cw_pixel(4, 48, 0x4208)
  cw_pixel(7, 48, 0x4208)
  cw_fill_rect(6, 48, 1, 4, 0x4208)

  # Flowers
  cw_pixel(50, 52, flower_color)
  cw_pixel(51, 52, flower_color)
  cw_pixel(58, 51, flower_color)
  cw_pixel(59, 51, flower_color)
end

# ============================================================
# Ambient life
# ============================================================
def draw_birds(now, dt, day_weight)
  if day_weight < 0.6
    bird_active = false
    return
  end
  if !bird_active && (rain_active || star_active)
    return
  end
  if !bird_active && (now - last_bird_time) > (120000 + (now & 127) * 1000)
    bird_active = true
    bird_x = -6.0
    bird_y = 6 + ((now >> 4) & 6)
  end
  if !bird_active
    return
  end
  bird_x = bird_x + 0.015 * dt
  var x = int(bird_x)
  var y = int(bird_y)
  if x >= 0 && x < 64
    cw_pixel(x, y, BIRD_COLOR)
  end
  if x - 1 >= 0 && x - 1 < 64
    cw_pixel(x - 1, y, BIRD_COLOR)
  end
  if x + 1 >= 0 && x + 1 < 64
    cw_pixel(x + 1, y, BIRD_COLOR)
  end
  if x - 2 >= 0 && x - 2 < 64
    cw_pixel(x - 2, y + 1, BIRD_COLOR)
  end
  if x + 2 >= 0 && x + 2 < 64
    cw_pixel(x + 2, y + 1, BIRD_COLOR)
  end
  if bird_x > 70.0
    bird_active = false
    last_bird_time = now
  end
end

def draw_shooting_star(now, dt, night_weight)
  if night_weight < 0.5
    return
  end
  if !star_active && !bird_active && !rain_active
    if (now & 8191) < 3 && (now - star_start) > 240000
      star_active = true
      star_start = now
      star_x = real((now >> 2) & 48)
      star_y = real(2 + ((now >> 5) & 7))
    else
      return
    end
  end
  if !star_active
    return
  end
  star_x = star_x + 0.04 * dt
  star_y = star_y + 0.02 * dt
  var x = int(star_x)
  var y = int(star_y)
  if x >= 0 && x < 64 && y >= 0 && y < 24
    cw_pixel(x, y, 0xFFFF)
    if x - 1 >= 0
      cw_pixel(x - 1, y, 0xBDF7)
    end
    if x - 2 >= 0
      cw_pixel(x - 2, y + 1, 0xAD55)
    end
    if x - 3 >= 0
      cw_pixel(x - 3, y + 1, STAR_TAIL_COLOR)
    end
  end
  if now - star_start > 800
    star_active = false
  end
end

def draw_duck_sprite(x, y, water_color)
  var body = 0xC618
  var head = 0x4208
  if duck_dir == 1
    cw_pixel(x, y, body)
    cw_pixel(x + 1, y, body)
    cw_pixel(x + 2, y - 1, head)
    if x - 1 >= 0
      cw_pixel(x - 1, y + 1, interpolate_color(water_color, 0xFFFF, 0.22))
    end
  else
    cw_pixel(x, y, body)
    cw_pixel(x + 1, y, body)
    cw_pixel(x, y - 1, head)
    if x + 2 < 64
      cw_pixel(x + 2, y + 1, interpolate_color(water_color, 0xFFFF, 0.22))
    end
  end
end

def draw_duck(water_color, now, dt)
  var hour = cw_hour24()
  if hour < 7 || hour >= 19
    return
  end
  var x_min = -4
  var x_max = 42

  if duck_pause
    if now >= duck_pause_until
      duck_pause = false
      duck_dir = -duck_dir
      last_duck_time = now
    else
      var bob = 1
      if ((now / 800) & 1) != 0
        bob = 0
      end
      var px = int(duck_x)
      var py = 35 + bob
      if py < 34
        py = 34
      elif py > 36
        py = 36
      end
      if px < -2 || px > 61
        return
      end
      draw_duck_sprite(px, py, water_color)
      return
    end
  end

  duck_x = duck_x + duck_dir * 0.006 * dt
  if duck_x >= x_max
    duck_x = real(x_max)
    duck_pause = true
    duck_pause_until = now + 15000 + (now & 8191)
  elif duck_x <= x_min
    duck_x = real(x_min)
    duck_pause = true
    duck_pause_until = now + 15000 + ((now >> 3) & 8191)
  end
  if duck_x < x_min
    duck_x = real(x_min)
  end
  if duck_x > x_max
    duck_x = real(x_max)
  end
  var bob2 = 1
  if ((now / 800) & 1) != 0
    bob2 = 0
  end
  var x = int(duck_x)
  var y = 35 + bob2
  if y < 34
    y = 34
  elif y > 36
    y = 36
  end
  if x < -2 || x > 61
    return
  end
  draw_duck_sprite(x, y, water_color)
end

def draw_dawn_mist(time, sky_bot)
  if time < 5.0 || time >= 7.0
    return
  end
  var a = time - 5.0
  if time >= 6.0
    a = 7.0 - time
  end
  var alpha = a * 0.14
  var mist = interpolate_color(sky_bot, 0xFFFF, alpha)
  cw_fill_rect(0, 23, 64, 3, mist)
end

def draw_rain(now, dt, sky_bot)
  if !rain_active
    if bird_active || star_active
      return
    end
    var hour = cw_hour24()
    if hour < 6 || hour >= 18
      return
    end
    if (now & 8191) < 2 && (now - last_rain_time) > 180000
      rain_active = true
      rain_start = now
      last_rain_time = now
    else
      return
    end
  end
  if now - rain_start > 5000
    rain_active = false
    return
  end
  var rain_c = 0xBDF7
  var i = 0
  while i < 4
    var x = 8 + i * 12 + ((now >> 3) & 7)
    var y = int((now - rain_start) * 0.08) % 24
    y = (y + i * 6) % 24
    if y <= 21 && x >= 0 && x < 64
      cw_pixel(x, y, rain_c)
      cw_pixel(x, y + 1, rain_c)
      if x - 1 >= 0
        cw_pixel(x - 1, y + 2, rain_c)
      end
    end
    i = i + 1
  end
end

# ============================================================
# Clock HUD (bottom-right, bold 5x7 digits with blinking colon + shadow)
# ============================================================
var HOUSE_DIGITS = [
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

def draw_house_digit(x, y, d, col, shadow)
  var rows = HOUSE_DIGITS[d]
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
        cw_fill_rect(x + s0 + 1, y + r + 1, c - s0, 1, shadow)
      else
        c = c + 1
      end
    end
    c = 0
    while c < 5
      if ((bits >> (4 - c)) & 1) != 0
        var m0 = c
        while c < 5 && ((bits >> (4 - c)) & 1) != 0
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

def draw_clock_digits(hour, minute, sky_color, now)
  var text_color = 0xE73C
  if hour >= 8 && hour < 17
    text_color = 0xE6D2
  end
  var x = 36
  var y = 55
  draw_house_digit(x, y, int(hour / 10), text_color, 0x0000)
  draw_house_digit(x + 6, y, hour % 10, text_color, 0x0000)
  var ccol = cw_scale_color(text_color, 0.38)
  if int(now / 1000) % 2 == 0
    ccol = text_color
  end
  cw_fill_rect(48, 56, 2, 2, ccol)
  cw_fill_rect(48, 59, 2, 2, ccol)
  draw_house_digit(x + 15, y, int(minute / 10), text_color, 0x0000)
  draw_house_digit(x + 21, y, minute % 10, text_color, 0x0000)
end

# ============================================================
# setup / update
# ============================================================
def setup()
  var now = cw_millis()
  last_ms = now
  cloud1_x = 0.0
  cloud2_x = 30.0
  last_ripple_update = 0
  ripple_offset = 0
  bird_x = -6.0
  bird_y = 8.0
  last_bird_time = now
  bird_active = false
  duck_x = -4.0
  duck_bob_phase = 0
  last_duck_time = now
  duck_dir = 1
  duck_pause = false
  duck_pause_until = 0
  star_active = false
  star_x = 0.0
  star_y = 0.0
  star_start = 0
  rain_active = false
  rain_start = 0
  last_rain_time = now

  build_geometry()
  BIRD_COLOR = interpolate_color(get_sky_color(12, 0), 0x0000, 0.55)
  STAR_TAIL_COLOR = interpolate_color(get_sky_color(2, 0), 0xFFFF, 0.1)

  cw_clear(0x0000)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 32
  end

  var hour = cw_hour24()
  var minute = cw_minute()
  var sky_color = get_sky_color(hour, minute)

  # Layer 1: sky and stars
  draw_sky(sky_color, hour)

  # Layer 2: sun/moon
  draw_sun_moon(hour, minute)

  # Layer 3: clouds
  draw_clouds(hour, dt)

  # 4-period scene color weights
  var scene_time = hour + minute / 60.0
  var weights = get_time_weights(scene_time)

  # Ambient birds (day) / shooting star (night)
  draw_birds(now, dt, weights[2])
  draw_shooting_star(now, dt, weights[0])

  # Layer 4: mountains + dawn mist
  var mtn_rear = blend_scene(MTN_REAR, weights)
  var mtn_front = blend_scene(MTN_FRONT, weights)
  draw_mountains(mtn_rear, mtn_front)
  draw_dawn_mist(scene_time, sky_color)

  # Layer 5: water
  var water = blend_scene(WATER_PALETTE, weights)
  var grass = blend_scene(GRASS_PALETTE, weights)
  var sun = compute_sun_state(scene_time)
  draw_water(water, sky_color, sun[0], sun[2], grass)

  if now - last_ripple_update > 500
    ripple_offset = (ripple_offset + 1) % 12
    last_ripple_update = now
  end
  var ripple_color = interpolate_color(water, 0xFFFF, 0.22)
  cw_fill_rect(10 + ripple_offset, 34, 4, 1, ripple_color)
  cw_fill_rect(4 + (12 - ripple_offset), 36, 5, 1, ripple_color)
  cw_fill_rect(15 + ripple_offset, 38, 3, 1, ripple_color)
  cw_fill_rect(14 + (12 - ripple_offset), 40, 5, 1, ripple_color)
  cw_fill_rect(12 + ripple_offset, 42, 4, 1, ripple_color)

  draw_duck(water, now, dt)

  # Layer 6: foreground
  var path = blend_scene(PATH_PALETTE, weights)
  var tree = blend_scene(TREE_PALETTE, weights)
  var leaves = blend_scene(LEAVES_PALETTE, weights)
  var fence = blend_scene(FENCE_PALETTE, weights)
  var flower = blend_scene(FLOWER_PALETTE, weights)
  var light_on = (hour >= 19 || hour < 6)
  draw_foreground(grass, path, tree, leaves, fence, flower, light_on)

  draw_rain(now, dt, sky_color)

  # Layer 7: clock HUD
  draw_clock_digits(cw_hour(), minute, sky_color, now)

  last_ms = now
end
