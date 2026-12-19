# Retro time-circuit car clockface in Berry.
#
# Dusk outrun scene: a stainless retro sports car rear view dominates the lower frame,
# glowing flux capacitor visible through the rear glass, while an outrun sun,
# stars and the Hill Valley clock tower sit on the horizon behind it. A small
# wired time-circuits console panel at top-left shows PRESENT time in crisp
# 5x7 pixel digits (blinking colon) with a tiny micro-font label and D/E
# ghost-segment backdrop. Road bands, light reflections, stars, cable pulse,
# flux capacitor and taillights animate lightly around the car.

import math
import string

var last_ms = 0
var scroll = 0.0

# Precomputed scene tables (filled in setup)
var sky_cols = []
var sun_spans = []
var body_spans = []
var glass_spans = []
var label_runs = []
var dmc_runs = []

# Palette (filled in setup)
var outline_c = 0
var silver_hi = 0
var silver = 0
var silver_mid = 0
var bumper_hi = 0
var bumper_mid = 0
var bumper_lo = 0
var glass_c = 0
var glass_hi = 0
var seat_c = 0
var star_bright = 0
var star_dim = 0
var tower_c = 0
var tower_hi = 0
var terrain_c = 0
var grid_c = 0
var grid_v = 0
var road_a = 0
var road_b = 0
var edge_c = 0
var sun_gap = 0
var panel_frame = 0
var panel_hi = 0
var panel_lo = 0
var panel_screen = 0
var label_c = 0
var time_c = 0
var ghost_c = 0
var plate_c = 0
var plate_border = 0
var dmc_c = 0
var cable_c = 0
var cable_dark = 0
var tail_red = 0
var tail_hi = 0
var tail_amber = 0
var tail_white = 0
var tire_c = 0
var tire_hi = 0
var shadow_c = 0
var dash_c = 0

# Stars (visible sky area: right of panel, avoiding sun and tower)
var STAR_X = [37, 44, 50, 63, 38, 47, 52, 62, 41, 36, 49, 63, 43, 48, 54]
var STAR_Y = [2, 4, 1, 3, 8, 7, 9, 11, 10, 5, 5, 15, 1, 10, 14]




# 3x5 micro glyph rows, bit 2 = left column, bit 0 = right column.
def glyph_rows(ch)
  if ch == "P"
    return [7, 5, 7, 4, 4]
  elif ch == "R"
    return [6, 5, 6, 5, 5]
  elif ch == "E"
    return [7, 4, 6, 4, 7]
  elif ch == "S"
    return [7, 4, 7, 1, 7]
  elif ch == "N"
    return [5, 7, 5, 5, 5]
  elif ch == "T"
    return [7, 2, 2, 2, 2]
  elif ch == "D"
    return [6, 5, 5, 5, 6]
  elif ch == "M"
    return [5, 7, 7, 5, 5]
  elif ch == "C"
    return [7, 4, 4, 4, 7]
  end
  return [0, 0, 0, 0, 0]
end

def add_glyph_runs(runs, ch, ox, oy)
  var rows = glyph_rows(ch)
  var r = 0
  while r < 5
    var mask = rows[r]
    var c = 0
    while c < 3
      if ((mask >> (2 - c)) & 1) == 1
        var w = 1
        while c + w < 3 && (((mask >> (2 - (c + w))) & 1) == 1)
          w = w + 1
        end
        runs.push([ox + c, oy + r, w])
        c = c + w
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def setup()
  last_ms = cw_millis()
  scroll = 0.0

  outline_c = cw_rgb(24, 28, 42)
  silver_hi = cw_rgb(224, 230, 242)
  silver = cw_rgb(170, 178, 196)
  silver_mid = cw_rgb(126, 136, 158)
  bumper_hi = cw_rgb(82, 88, 104)
  bumper_mid = cw_rgb(38, 40, 52)
  bumper_lo = cw_rgb(20, 22, 30)
  glass_c = cw_rgb(6, 10, 22)
  glass_hi = cw_rgb(20, 30, 56)
  seat_c = cw_rgb(18, 20, 34)
  star_bright = cw_rgb(232, 238, 255)
  star_dim = cw_rgb(126, 132, 172)
  tower_c = cw_rgb(18, 14, 40)
  tower_hi = cw_rgb(50, 30, 76)
  terrain_c = cw_rgb(16, 10, 30)
  grid_c = cw_rgb(54, 24, 80)
  grid_v = cw_rgb(40, 20, 64)
  road_a = cw_rgb(30, 30, 48)
  road_b = cw_rgb(50, 46, 78)
  edge_c = cw_rgb(116, 226, 250)
  panel_frame = cw_rgb(30, 34, 44)
  panel_hi = cw_rgb(92, 100, 116)
  panel_lo = cw_rgb(14, 16, 24)
  panel_screen = cw_rgb(2, 8, 5)
  label_c = cw_rgb(38, 164, 78)
  time_c = cw_rgb(128, 255, 148)
  ghost_c = cw_rgb(6, 30, 16)
  plate_c = cw_rgb(232, 232, 222)
  plate_border = cw_rgb(22, 24, 34)
  dmc_c = cw_rgb(26, 44, 112)
  cable_c = cw_rgb(246, 152, 44)
  cable_dark = cw_rgb(64, 28, 16)
  tail_red = cw_rgb(232, 38, 42)
  tail_hi = cw_rgb(255, 118, 98)
  tail_amber = cw_rgb(246, 160, 38)
  tail_white = cw_rgb(226, 230, 238)
  tire_c = cw_rgb(12, 12, 18)
  tire_hi = cw_rgb(38, 42, 56)
  shadow_c = cw_rgb(8, 8, 16)
  dash_c = cw_rgb(226, 214, 172)

  # Sky gradient rows 0..19
  sky_cols = []
  var top_c = cw_rgb(8, 6, 34)
  var mid1_c = cw_rgb(28, 14, 64)
  var mid2_c = cw_rgb(72, 24, 104)
  var low_c = cw_rgb(128, 34, 122)
  var bot_c = cw_rgb(192, 54, 112)
  var y = 0
  while y < 20
    var col = top_c
    if y <= 8
      col = cw_lerp_color(top_c, mid1_c, y / 8.0)
    elif y <= 13
      col = cw_lerp_color(mid1_c, mid2_c, (y - 8) / 5.0)
    elif y <= 17
      col = cw_lerp_color(mid2_c, low_c, (y - 13) / 4.0)
    else
      col = cw_lerp_color(low_c, bot_c, (y - 17) / 2.0)
    end
    sky_cols.push(col)
    y = y + 1
  end

  # Retro outrun sun (half disc above horizon, centered x=43)
  sun_spans = []
  var sun_w = [5, 7, 9, 11, 13, 13, 13]
  var sun_c = [
    cw_rgb(255, 240, 150), cw_rgb(255, 220, 110), cw_rgb(255, 188, 90),
    cw_rgb(255, 152, 84), cw_rgb(255, 116, 96), cw_rgb(255, 84, 116),
    cw_rgb(240, 62, 136)
  ]
  y = 13
  var si = 0
  while y <= 19
    var sw = sun_w[si]
    sun_spans.push([y, 43 - int(sw / 2), sw, sun_c[si]])
    si = si + 1
    y = y + 1
  end

  # Car body silhouette row spans (rear view, centered at x=31.5)
  body_spans = []
  var row_y = [
    21, 22, 23, 24, 25, 26, 27, 28, 29, 30,
    31, 32, 33, 34, 35, 36, 37, 38, 39, 40,
    41, 42, 43, 44, 45, 46, 47, 48, 49, 50
  ]
  var row_w = [
    10, 16, 20, 22, 24, 24, 24, 24, 24, 26,
    28, 30, 34, 36, 38, 40, 40, 40, 40, 40,
    40, 40, 40, 40, 40, 40, 40, 40, 40, 40
  ]
  var i = 0
  while i < size(row_y)
    var ry = row_y[i]
    var rw = row_w[i]
    var rx = 32 - int(rw / 2)
    var rc = silver
    if ry <= 24
      rc = silver_hi
    elif ry <= 31
      rc = silver
    elif ry <= 36
      rc = silver_hi
    elif ry <= 41
      rc = silver
    elif ry <= 45
      rc = silver_mid
    elif ry == 46
      rc = bumper_hi
    elif ry <= 49
      rc = bumper_mid
    else
      rc = bumper_lo
    end
    body_spans.push([ry, rx, rw, rc])
    i = i + 1
  end

  # Rear glass spans
  glass_spans = []
  var gy = 23
  while gy <= 32
    var gx = 25
    var gw = 14
    if gy == 23
      gx = 27
      gw = 10
    elif gy == 24
      gx = 26
      gw = 12
    elif gy == 32
      gx = 26
      gw = 12
    end
    glass_spans.push([gy, gx, gw])
    gy = gy + 1
  end

  # Static micro-font runs for panel label and license plate
  label_runs = []
  add_glyph_runs(label_runs, "P", 5, 4)
  add_glyph_runs(label_runs, "R", 9, 4)
  add_glyph_runs(label_runs, "E", 13, 4)
  add_glyph_runs(label_runs, "S", 17, 4)
  add_glyph_runs(label_runs, "E", 21, 4)
  add_glyph_runs(label_runs, "N", 25, 4)
  add_glyph_runs(label_runs, "T", 29, 4)

  dmc_runs = []
  add_glyph_runs(dmc_runs, "D", 26, 40)
  add_glyph_runs(dmc_runs, "M", 30, 40)
  add_glyph_runs(dmc_runs, "C", 34, 40)

  # Keep a dummy color referenced in setup so palette keys stay consistent
  sun_gap = sky_cols[17]

  cw_clear(0x0000)
end

def draw_sky(now)
  var y = 0
  while y < 20
    cw_fill_rect(0, y, 64, 1, sky_cols[y])
    y = y + 1
  end

  # Retro sun
  var i = 0
  while i < size(sun_spans)
    var s = sun_spans[i]
    cw_fill_rect(s[1], s[0], s[2], 1, s[3])
    i = i + 1
  end

  # Twinkling stars
  i = 0
  var n = size(STAR_X)
  while i < n
    var ph = (int(now / 280) + i * 3) % 7
    if ph != 0
      var sc = star_dim
      if ph <= 2
        sc = star_bright
      end
      cw_pixel(STAR_X[i], STAR_Y[i], sc)
    end
    i = i + 1
  end

  # Hill Valley clock tower silhouette on the right horizon
  cw_fill_rect(51, 17, 13, 3, tower_c)
  cw_fill_rect(58, 2, 1, 1, tower_c)
  cw_fill_rect(57, 3, 3, 1, tower_c)
  cw_fill_rect(56, 4, 5, 1, tower_c)
  cw_fill_rect(55, 5, 7, 1, tower_c)
  cw_fill_rect(56, 6, 5, 14, tower_c)
  cw_fill_rect(56, 9, 1, 8, tower_hi)
  cw_fill_rect(57, 11, 3, 3, cw_rgb(255, 230, 160))
  cw_fill_rect(58, 12, 1, 1, cw_rgb(54, 32, 48))
end

def draw_ground_road(now)
  cw_fill_rect(0, 20, 64, 44, terrain_c)

  # Terrain grid (visible in side wedges beside the car)
  cw_fill_rect(0, 23, 64, 1, grid_c)
  cw_fill_rect(0, 27, 64, 1, grid_c)
  cw_fill_rect(0, 32, 64, 1, grid_c)
  cw_fill_rect(0, 38, 64, 1, grid_c)
  cw_line(32, 20, 0, 34, grid_v)
  cw_line(32, 20, 0, 44, grid_v)
  cw_line(32, 20, 0, 58, grid_v)
  cw_line(32, 20, 63, 34, grid_v)
  cw_line(32, 20, 63, 44, grid_v)
  cw_line(32, 20, 63, 58, grid_v)

  # Perspective road rows: thin bands near horizon, thicker toward viewer
  var y = 20
  while y < 64
    var t = y - 20
    var z = 360.0 / (t + 8.0)
    var band = int(z * 1.15 + scroll) % 2
    var rc = road_a
    if band == 1
      rc = road_b
    end
    var half = int((t + 1) * 1.25)
    var x0 = 32 - half
    var rw = half * 2
    if x0 < 0
      x0 = 0
    end
    if x0 + rw > 64
      rw = 64 - x0
    end
    cw_fill_rect(x0, y, rw, 1, rc)
    y = y + 1
  end

  # Cyan neon road edges from vanishing point to screen edges
  cw_line(32, 20, -1, 46, edge_c)
  cw_line(32, 20, 64, 46, edge_c)

  # Center lane dashes on the visible bottom strip
  var off = int(scroll * 8.0) % 12
  var k = 0
  while k < 2
    var dy = 52 + ((off + k * 6) % 12)
    if dy < 62
      cw_fill_rect(31, dy, 2, 2, dash_c)
    end
    k = k + 1
  end

  # Pulsing tail-light reflections on the road below the car
  var pulse = 0.72 + 0.28 * math.sin(now / 260.0)
  var ry = 55
  while ry < 63
    var fade = 1.0 - (ry - 55) * 0.125
    var side_c = cw_scale_color(cw_rgb(170, 30, 38), pulse * fade)
    var core_r = cw_scale_color(cw_rgb(220, 52, 46), pulse * fade)
    cw_fill_rect(19, ry, 1, 1, side_c)
    cw_fill_rect(20, ry, 2, 1, core_r)
    cw_fill_rect(22, ry, 1, 1, side_c)
    cw_fill_rect(40, ry, 1, 1, side_c)
    cw_fill_rect(41, ry, 2, 1, core_r)
    cw_fill_rect(43, ry, 1, 1, side_c)
    ry = ry + 1
  end
end

def draw_wheels()
  # Ground shadow
  cw_fill_rect(7, 55, 50, 3, shadow_c)

  # Left rear tire (x=10..17)
  cw_fill_rect(11, 44, 6, 2, tire_c)
  cw_fill_rect(10, 46, 8, 8, tire_c)
  cw_fill_rect(11, 54, 6, 1, tire_c)
  cw_fill_rect(12, 55, 4, 1, tire_c)
  cw_fill_rect(11, 51, 6, 3, tire_hi)
  cw_fill_rect(13, 51, 2, 3, tire_c)

  # Right rear tire (x=46..53)
  cw_fill_rect(47, 44, 6, 2, tire_c)
  cw_fill_rect(46, 46, 8, 8, tire_c)
  cw_fill_rect(47, 54, 6, 1, tire_c)
  cw_fill_rect(48, 55, 4, 1, tire_c)
  cw_fill_rect(47, 51, 6, 3, tire_hi)
  cw_fill_rect(49, 51, 2, 3, tire_c)
end

def draw_flux(now)
  var p = 0.68 + 0.20 * math.sin(now / 150.0) + 0.12 * math.sin(now / 37.0)
  if p < 0.25
    p = 0.25
  elif p > 1.0
    p = 1.0
  end
  var glow = cw_scale_color(cw_rgb(255, 128, 20), 0.42 + 0.34 * p)
  var core = cw_scale_color(cw_rgb(255, 224, 110), 0.82 + 0.18 * p)
  var hot = cw_scale_color(cw_rgb(255, 255, 244), 0.86 + 0.14 * p)
  var hub = 31

  # Halo lines (slightly wider glow around the Y tubes)
  cw_line(30, 28, 27, 23, glow)
  cw_line(32, 28, 29, 23, glow)
  cw_line(31, 28, 34, 23, glow)
  cw_line(33, 28, 36, 23, glow)
  cw_line(30, 28, 30, 31, glow)
  cw_line(33, 28, 33, 31, glow)

  # Bright tube cores
  cw_line(31, 28, 28, 23, core)
  cw_line(32, 28, 35, 23, core)
  cw_line(31, 28, 31, 32, core)
  cw_line(32, 28, 32, 32, core)

  # White-hot hub and tube tips
  cw_fill_rect(31, 27, 2, 2, hot)
  cw_pixel(28, 23, hot)
  cw_pixel(35, 23, hot)
  cw_pixel(31, 32, hot)
  cw_pixel(32, 32, hot)

  # Occasional tiny arc flicker inside the window
  if (int(now / 80) % 11) == 0
    cw_pixel(27, 26, hot)
    cw_pixel(36, 30, hot)
  end
end

def draw_car(now)
  # Body silhouette with crisp dark outline
  var i = 0
  while i < size(body_spans)
    var s = body_spans[i]
    var by = s[0]
    var bx = s[1]
    var bw = s[2]
    var bc = s[3]
    cw_fill_rect(bx, by, bw, 1, outline_c)
    if bw > 2
      cw_fill_rect(bx + 1, by, bw - 2, 1, bc)
    end
    i = i + 1
  end

  # Metallic bevel on the body edges (light from upper left)
  i = 0
  while i < size(body_spans)
    var bs = body_spans[i]
    var ey = bs[0]
    var ex = bs[1]
    var ew = bs[2]
    if ew > 4
      if ey <= 45
        cw_pixel(ex + 1, ey, silver_hi)
        cw_pixel(ex + ew - 2, ey, silver_mid)
      else
        cw_pixel(ex + 1, ey, bumper_hi)
        cw_pixel(ex + ew - 2, ey, bumper_lo)
      end
    end
    i = i + 1
  end

  # Rear deck vents flanking the glass base
  cw_fill_rect(16, 34, 8, 2, cw_rgb(26, 30, 44))
  cw_fill_rect(40, 34, 8, 2, cw_rgb(26, 30, 44))
  cw_fill_rect(16, 34, 8, 1, cw_rgb(54, 60, 80))
  cw_fill_rect(40, 34, 8, 1, cw_rgb(54, 60, 80))

  # Rear glass
  i = 0
  while i < size(glass_spans)
    var g = glass_spans[i]
    var gc = glass_c
    if g[0] == 23
      gc = glass_hi
    end
    cw_fill_rect(g[1], g[0], g[2], 1, gc)
    i = i + 1
  end

  # Seat silhouettes at the glass corners
  cw_fill_rect(25, 29, 2, 3, seat_c)
  cw_fill_rect(37, 29, 2, 3, seat_c)

  draw_flux(now)

  # Rear light housing
  cw_fill_rect(13, 36, 38, 6, cw_rgb(16, 18, 28))
  # Left cluster: red / amber / reverse
  cw_fill_rect(14, 37, 5, 4, tail_red)
  cw_fill_rect(14, 37, 5, 1, tail_hi)
  cw_fill_rect(20, 37, 2, 4, tail_amber)
  cw_fill_rect(23, 37, 2, 4, tail_white)
  # Right cluster mirrored
  cw_fill_rect(45, 37, 5, 4, tail_red)
  cw_fill_rect(45, 37, 5, 1, tail_hi)
  cw_fill_rect(42, 37, 2, 4, tail_amber)
  cw_fill_rect(39, 37, 2, 4, tail_white)

  # License plate with micro lettering
  cw_fill_rect(25, 38, 14, 8, plate_border)
  cw_fill_rect(26, 39, 12, 6, plate_c)
  i = 0
  while i < size(dmc_runs)
    var r = dmc_runs[i]
    cw_fill_rect(r[0], r[1], r[2], 1, dmc_c)
    i = i + 1
  end

  # Lower valance + twin exhaust tips
  cw_fill_rect(18, 51, 28, 2, bumper_lo)
  cw_fill_rect(21, 51, 5, 2, bumper_hi)
  cw_fill_rect(22, 52, 3, 1, cw_rgb(10, 10, 16))
  cw_fill_rect(38, 51, 5, 2, bumper_hi)
  cw_fill_rect(39, 52, 3, 1, cw_rgb(10, 10, 16))
end

# 5x7 7-segment time-circuit digits (green phosphor + dark ghost segments).
var FLUX_SEG_DIGITS = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111]
var FLUX_SEG_RECTS = [
  [1, 0, 3, 1], [4, 1, 1, 2], [4, 4, 1, 2], [1, 6, 3, 1],
  [0, 4, 1, 2], [0, 1, 1, 2], [1, 3, 3, 1]
]

def draw_flux_digit(x, y, d, on_col, off_col)
  var mask = FLUX_SEG_DIGITS[d]
  var s = 0
  while s < 7
    var r = FLUX_SEG_RECTS[s]
    var col = off_col
    if (mask & (1 << s)) != 0
      col = on_col
    end
    cw_fill_rect(x + r[0], y + r[1], r[2], r[3], col)
    s = s + 1
  end
end

def draw_panel(hh, mm, ss)
  # Bezel
  cw_fill_rect(2, 2, 33, 17, panel_frame)
  cw_fill_rect(2, 2, 33, 1, panel_hi)
  cw_fill_rect(2, 2, 1, 17, panel_hi)
  cw_fill_rect(2, 18, 33, 1, panel_lo)
  cw_fill_rect(34, 2, 1, 17, panel_lo)
  # Screen
  cw_fill_rect(3, 3, 31, 15, panel_screen)
  # Corner rivets
  cw_pixel(3, 3, panel_hi)
  cw_pixel(33, 3, panel_hi)
  cw_pixel(3, 17, panel_hi)
  cw_pixel(33, 17, panel_hi)

  # PRESENT label (3x5 micro font)
  var i = 0
  while i < size(label_runs)
    var r = label_runs[i]
    cw_fill_rect(r[0], r[1], r[2], 1, label_c)
    i = i + 1
  end

  # Seven-segment time-circuit readout: ghost segments + green lit digits.
  draw_flux_digit(5, 10, int(hh / 10), time_c, ghost_c)
  draw_flux_digit(11, 10, hh % 10, time_c, ghost_c)
  var ccol = ghost_c
  if ss % 2 == 0
    ccol = time_c
  end
  cw_fill_rect(17, 11, 2, 2, ccol)
  cw_fill_rect(17, 14, 2, 2, ccol)
  draw_flux_digit(20, 10, int(mm / 10), time_c, ghost_c)
  draw_flux_digit(26, 10, mm % 10, time_c, ghost_c)
end

def draw_cable(now)
  # Twin-wire cable from panel to car roof (dark underlay + orange core)
  cw_line(33, 19, 41, 20, cable_dark)
  cw_line(41, 20, 37, 23, cable_dark)
  cw_line(33, 18, 41, 19, cable_c)
  cw_line(41, 19, 37, 22, cable_c)

  # Travelling pulse dot along the cable
  var t = (now % 1200) / 1200.0
  var px = 0
  var py = 0
  if t < 0.55
    var u = t / 0.55
    px = 33 + int(u * 8.0)
    py = 18 + int(u * 1.0)
  else
    var u2 = (t - 0.55) / 0.45
    px = 41 - int(u2 * 4.0)
    py = 19 + int(u2 * 3.0)
  end
  cw_pixel(px, py, cw_rgb(255, 248, 196))
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now
  scroll = scroll + (dt / 1000.0) * 1.6

  var hh = cw_hour()
  var mm = cw_minute()
  var ss = cw_second()

  draw_sky(now)
  draw_ground_road(now)
  draw_wheels()
  draw_car(now)
  draw_panel(hh, mm, ss)
  draw_cable(now)
end
