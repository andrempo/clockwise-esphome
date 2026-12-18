# Retroracer clockface in Berry.
#
# Homage to the SNES racer: pseudo-3D road with scrolling asphalt bands,
# red/white rumble strips, dashed center line, curves and roadside pines and
# marker poles rushing past. Above the horizon: time-of-day sky with sun/moon,
# stars, drifting clouds and a snow-capped mountain range that shifts with the
# bends. The player's red sports coupe hugs the road at bottom center while a
# slim dark arcade HUD bar at the top shows the clock in yellow digits
# (blinking colon). The bottom strip is a dashboard with a live speed readout,
# speed bar and pulsing nitro gauge.

import math
import string

var PI = 3.14159265
var TWO_PI = 6.2831853

# Screen layout
var HUD_H = 11          # slim top clock bar rows 0..10
var SKY_TOP = 11
var HORIZON = 30        # horizon row (mountain base / grass starts)
var ROAD_TOP = 31
var ROAD_BOT = 53
var DASH_TOP = 54

var last_ms = 0
var scroll = 0.0
var speed_factor = 0.9
var palette = []        # time-of-day keyframes
var mtn_profile = []    # mountain heights across width

var STAR_X = [
  3, 9, 15, 22, 28, 35, 41, 48, 54, 60, 6, 19, 32, 45, 57,
  12, 25, 38, 51, 29
]
var STAR_Y = [
  14, 17, 13, 16, 19, 14, 18, 13, 17, 15, 21, 22, 16, 19, 22,
  20, 24, 21, 23, 25
]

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

def setup()
  last_ms = cw_millis()
  scroll = 0.0
  speed_factor = 0.9

  # Keyframes: [hour, sky_top, sky_bottom, grass_a, grass_b, mountain,
  #             road_a, road_b, daylight 0..1]
  var night_top = rgb(4, 6, 24)
  var night_bot = rgb(14, 18, 52)
  var night_ga = rgb(10, 30, 22)
  var night_gb = rgb(7, 22, 17)
  var night_mt = rgb(20, 24, 50)
  var night_ra = rgb(40, 42, 56)
  var night_rb = rgb(32, 34, 46)

  var day_top = rgb(34, 116, 222)
  var day_bot = rgb(148, 204, 252)
  var day_ga = rgb(52, 132, 64)
  var day_gb = rgb(42, 112, 54)
  var day_mt = rgb(104, 128, 168)
  var day_ra = rgb(92, 94, 106)
  var day_rb = rgb(80, 82, 94)

  var dusk_top = rgb(58, 38, 106)
  var dusk_bot = rgb(240, 126, 66)
  var dusk_ga = rgb(34, 62, 38)
  var dusk_gb = rgb(27, 50, 31)
  var dusk_mt = rgb(76, 56, 96)
  var dusk_ra = rgb(86, 72, 82)
  var dusk_rb = rgb(74, 60, 70)

  palette = [
    [0.0,  night_top, night_bot, night_ga, night_gb, night_mt, night_ra, night_rb, 0.0],
    [5.0,  night_top, night_bot, night_ga, night_gb, night_mt, night_ra, night_rb, 0.0],
    [6.5,  dusk_top,  dusk_bot,  dusk_ga,  dusk_gb,  dusk_mt,  dusk_ra,  dusk_rb,  0.35],
    [9.0,  day_top,   day_bot,   day_ga,   day_gb,   day_mt,   day_ra,   day_rb,   1.0],
    [16.5, day_top,   day_bot,   day_ga,   day_gb,   day_mt,   day_ra,   day_rb,   1.0],
    [18.0, dusk_top,  dusk_bot,  dusk_ga,  dusk_gb,  dusk_mt,  dusk_ra,  dusk_rb,  0.35],
    [19.5, night_top, night_bot, night_ga, night_gb, night_mt, night_ra, night_rb, 0.0],
    [24.0, night_top, night_bot, night_ga, night_gb, night_mt, night_ra, night_rb, 0.0],
  ]

  # Mountain silhouette profile (wider than screen so we can scroll it).
  mtn_profile = []
  var i = 0
  while i < 96
    var h = 4.2 + 2.2 * math.sin(i * 0.17) + 1.3 * math.sin(i * 0.41 + 1.1) + 0.6 * math.sin(i * 0.83 + 0.4)
    var hi = int(h + 0.5)
    if hi < 1
      hi = 1
    elif hi > 8
      hi = 8
    end
    mtn_profile.push(hi)
    i = i + 1
  end

  cw_clear(0x0000)
end

# Return interpolated palette slice [sky_top, sky_bot, grass_a, grass_b,
#                                     mountain, road_a, road_b, daylight].
def get_palette(hours)
  var n = size(palette)
  var i = 0
  while i < n - 2 && hours >= palette[i + 1][0]
    i = i + 1
  end
  var a = palette[i]
  var b = palette[i + 1]
  var span = b[0] - a[0]
  var t = 0.0
  if span > 0.0
    t = (hours - a[0]) / span
  end
  if t < 0.0
    t = 0.0
  elif t > 1.0
    t = 1.0
  end
  var out = []
  var k = 1
  while k <= 7
    out.push(lerp_color(a[k], b[k], t))
    k = k + 1
  end
  var d = a[8] + (b[8] - a[8]) * t
  if d < 0.0
    d = 0.0
  elif d > 1.0
    d = 1.0
  end
  out.push(d)
  return out
end

def draw_sky_and_mountains(pal, hours, now, curve)
  var sky_top = pal[0]
  var sky_bot = pal[1]
  var mtn_c = pal[4]
  var daylight = pal[7]

  # Sky gradient rows 11..29
  var y = SKY_TOP
  while y < HORIZON
    cw_fill_rect(0, y, 64, 1, lerp_color(sky_top, sky_bot, (y - SKY_TOP) / real(18)))
    y = y + 1
  end

  # Stars at night
  if daylight < 0.45
    var i = 0
    var ns = size(STAR_X)
    while i < ns
      if ((now / 260) + i * 29) % 7 != 0
        var scol = rgb(236, 240, 255)
        if i % 4 == 0
          scol = rgb(180, 198, 255)
        end
        cw_pixel(STAR_X[i], STAR_Y[i], scol)
      end
      i = i + 1
    end
  end

  # Sun or moon
  if hours > 5.5 && hours < 18.5
    var frac = (hours - 5.5) / 13.0
    var sx = 7 + int(frac * 50.0)
    var sy = 29 - int(math.sin(frac * PI) * 11.0)
    cw_fill_circle(sx, sy, 2, rgb(255, 224, 104))
    cw_pixel(sx, sy - 1, rgb(255, 248, 196))
    cw_pixel(sx - 1, sy, rgb(255, 240, 160))
  else
    var nh = hours - 18.0
    if hours < 18.0
      nh = hours + 6.0
    end
    var frac = nh / 12.0
    if frac < 0.0
      frac = 0.0
    elif frac > 1.0
      frac = 1.0
    end
    var mx = 7 + int(frac * 50.0)
    var my = 29 - int(math.sin(frac * PI) * 11.0)
    cw_fill_circle(mx, my, 2, rgb(214, 224, 252))
    cw_pixel(mx - 1, my - 1, rgb(168, 182, 222))
    cw_pixel(mx + 1, my, rgb(168, 182, 222))
  end

  # Drifting clouds
  var cloud_c = lerp_color(rgb(46, 54, 86), rgb(246, 250, 255), daylight)
  var cloud_d = lerp_color(rgb(30, 36, 64), rgb(196, 216, 244), daylight)
  var c1 = int((now / 140.0)) % 88 - 10
  cw_fill_rect(c1, 17, 9, 2, cloud_c)
  cw_fill_rect(c1 + 2, 16, 5, 1, cloud_c)
  cw_fill_rect(c1 + 1, 19, 7, 1, cloud_d)
  var c2 = (int((now / 210.0)) + 44) % 88 - 10
  cw_fill_rect(c2, 23, 7, 1, cloud_c)
  cw_fill_rect(c2 + 2, 22, 4, 1, cloud_c)
  cw_fill_rect(c2 + 1, 24, 5, 1, cloud_d)

  # Mountain range, shifted by the bend for parallax.
  var snow_c = lerp_color(rgb(132, 148, 190), rgb(248, 252, 255), daylight)
  var shade_c = lerp_color(rgb(12, 16, 38), rgb(72, 92, 132), daylight)
  var shift = int(curve * 11.0)
  var x = 0
  while x < 64
    var idx = (x + shift + 16) % 96
    if idx < 0
      idx = idx + 96
    end
    var h = mtn_profile[idx]
    var top = HORIZON - h
    cw_fill_rect(x, top, 1, h, mtn_c)
    if h >= 6
      cw_fill_rect(x, top, 1, 2, snow_c)
    end
    # Darker ridge on one slope for depth
    if h >= 4 && idx % 7 < 2
      cw_fill_rect(x, top + 2, 1, h - 2, shade_c)
    end
    x = x + 1
  end
end

# Draw one roadside object. kind: 0 = pine, 1 = round tree, 2 = marker pole.
def draw_roadside(x, y, h, t, kind, tree_c, tree_hi, trunk_c)
  if kind == 0
    # Pine: brown trunk and a tapered leafy skirt.
    var trunk_h = 1 + int(t * 2.0)
    cw_fill_rect(x, y - trunk_h, 1, trunk_h, trunk_c)
    var top = y - h
    var r = 0
    var rows = h - trunk_h
    while r < rows
      var w = 1 + (r * (1 + int(t * 3.0))) / rows
      if w < 1
        w = 1
      end
      var col = tree_c
      if r % 2 == 0
        col = tree_hi
      end
      cw_fill_rect(x - w / 2, top + r, w, 1, col)
      r = r + 1
    end
  elif kind == 1
    # Round leafy tree: trunk + blocky canopy.
    var trunk_h = 1 + int(t * 2.5)
    cw_fill_rect(x, y - trunk_h, 1, trunk_h, trunk_c)
    var rad = 1 + int(t * 2.2)
    var cy = y - trunk_h - rad
    cw_fill_rect(x - rad, cy - rad, rad * 2 + 1, rad * 2 + 1, tree_c)
    cw_fill_circle(x, cy, rad, tree_c)
    cw_pixel(x - 1, cy - 1, tree_hi)
    cw_pixel(x, cy - rad, tree_hi)
  else
    # Red/white marker pole with a tiny top flag.
    var r = 0
    while r < h
      var col = rgb(224, 224, 228)
      if r % 2 == 0
        col = rgb(224, 48, 40)
      end
      cw_fill_rect(x, y - h + r, 1, 1, col)
      r = r + 1
    end
    cw_fill_rect(x, y - h - 1, 3, 1, rgb(248, 200, 48))
    cw_fill_rect(x + 2, y - h, 1, 1, rgb(248, 200, 48))
  end
end

def draw_road_and_ground(pal, curve, now)
  var grass_a = pal[2]
  var grass_b = pal[3]
  var road_a = pal[5]
  var road_b = pal[6]
  var daylight = pal[7]

  var tree_c = lerp_color(rgb(10, 42, 26), rgb(26, 118, 52), daylight)
  var tree_hi = lerp_color(rgb(18, 62, 36), rgb(62, 166, 74), daylight)
  var trunk_c = lerp_color(rgb(28, 20, 18), rgb(98, 64, 40), daylight)
  var line_c = lerp_color(rgb(196, 200, 214), rgb(250, 250, 250), daylight)
  var dash_c = lerp_color(rgb(188, 180, 112), rgb(250, 232, 132), daylight)
  var rumble_r = lerp_color(rgb(150, 32, 34), rgb(226, 44, 40), daylight)
  var rumble_w = lerp_color(rgb(182, 188, 200), rgb(246, 246, 250), daylight)

  # Ground rows with scrolling mowing stripes.
  var y = HORIZON
  while y <= ROAD_BOT
    var t = (y - HORIZON) / real(23.0)
    if t < 0.0
      t = 0.0
    end
    var d = 1.0 / (t + 0.06)
    var q = d * 1.4 + scroll
    var band = int(math.floor(q)) % 2
    var gcol = grass_a
    if band == 1
      gcol = grass_b
    end
    cw_fill_rect(0, y, 64, 1, gcol)
    y = y + 1
  end

  # Road rows from just under the horizon down to the bottom.
  y = ROAD_TOP
  while y <= ROAD_BOT
    var t = (y - HORIZON) / real(23.0)
    var d = 1.0 / (t + 0.06)
    var q = d * 1.4 + scroll
    var band = int(math.floor(q)) % 2

    var center = 32.0 + curve * (5.0 * t + 20.0 * (1.0 - t) * (1.0 - t))
    var half = 1.5 + t * t * 25.0

    var rcol = road_a
    if band == 1
      rcol = road_b
    end

    var xl = int(math.floor(center - half))
    var xr = int(math.floor(center + half))
    cw_fill_rect(xl, y, xr - xl + 1, 1, rcol)

    # White edge lines
    cw_fill_rect(xl, y, 1, 1, line_c)
    cw_fill_rect(xr, y, 1, 1, line_c)

    # Red/white rumble strips outside the edge lines
    if t > 0.10
      var rw = 1 + int(t * 2.4)
      var rc = rumble_w
      if band == 0
        rc = rumble_r
      end
      cw_fill_rect(xl - rw, y, rw, 1, rc)
      cw_fill_rect(xr + 1, y, rw, 1, rc)
    end

    # Dashed center line (wider as it approaches the camera)
    if band == 1
      var cw_px = 1 + int(t * 1.8)
      var cx0 = int(math.floor(center)) - cw_px / 2
      cw_fill_rect(cx0, y, cw_px, 1, dash_c)
    end
    y = y + 1
  end

  # Roadside objects placed by world slot, drawn far to near.
  var step = 1.6
  var base_n = int(math.floor(scroll / step))
  var s = 6
  while s >= 0
    var n = base_n + s + 1
    var d = n * step - scroll
    if d > 0.55
      var t = 1.0 / d - 0.06
      if t > 0.09 && t <= 1.02
        var y = int(HORIZON + t * 23.0)
        var center = 32.0 + curve * (5.0 * t + 20.0 * (1.0 - t) * (1.0 - t))
        var half = 1.5 + t * t * 25.0
        var side = 1
        if n % 2 == 0
          side = -1
        end
        var x = int(center + side * (half + 1.5 + t * 1.0))
        if x >= -2 && x <= 65
          var h = int(2.0 + t * 9.5)
          var kind = n % 3
          if kind < 0
            kind = kind + 3
          end
          draw_roadside(x, y, h, t, kind, tree_c, tree_hi, trunk_c)
        end
      end
    end
    s = s - 1
  end
end

def draw_car(cx, top, brake_on)
  var body = rgb(204, 28, 34)
  var hi = rgb(246, 76, 62)
  var lo = rgb(124, 16, 24)
  var glass = rgb(44, 76, 118)
  var glass_hi = rgb(104, 148, 192)
  var tire = rgb(12, 12, 16)
  var rim = rgb(90, 94, 108)
  var bumper = rgb(44, 44, 56)
  var bumper_hi = rgb(78, 78, 94)
  var plate = rgb(236, 228, 190)
  var tail_off = rgb(255, 104, 76)
  var tail_on = rgb(255, 214, 110)
  var tail = tail_off
  if brake_on
    tail = tail_on
  end

  # Rear tires tucked under the fenders (1 px flare on each side)
  cw_fill_rect(cx - 9, top + 6, 3, 5, tire)
  cw_fill_rect(cx + 7, top + 6, 3, 5, tire)
  cw_pixel(cx - 9, top + 8, rim)
  cw_pixel(cx + 9, top + 8, rim)

  # Roof and sloped rear window (coupe silhouette)
  cw_fill_rect(cx - 4, top, 9, 1, body)
  cw_fill_rect(cx - 5, top + 1, 11, 1, body)
  cw_fill_rect(cx - 3, top + 1, 7, 1, glass)
  cw_fill_rect(cx - 3, top + 1, 2, 1, glass_hi)
  cw_fill_rect(cx - 6, top + 2, 13, 1, body)
  cw_fill_rect(cx - 4, top + 2, 9, 1, glass)
  cw_fill_rect(cx + 1, top + 2, 2, 1, glass_hi)

  # Shoulders and trunk lid (subtle edge highlights, no wing)
  cw_fill_rect(cx - 7, top + 3, 15, 1, body)
  cw_fill_rect(cx - 7, top + 3, 2, 1, hi)
  cw_fill_rect(cx + 6, top + 3, 2, 1, hi)
  cw_fill_rect(cx - 8, top + 4, 17, 1, body)
  cw_fill_rect(cx - 8, top + 4, 2, 1, hi)
  cw_fill_rect(cx + 7, top + 4, 2, 1, hi)

  # Rear fascia and taillight clusters
  cw_fill_rect(cx - 8, top + 5, 17, 2, body)
  cw_fill_rect(cx - 8, top + 5, 4, 1, tail)
  cw_fill_rect(cx + 5, top + 5, 4, 1, tail)
  cw_fill_rect(cx - 8, top + 6, 4, 1, lo)
  cw_fill_rect(cx + 5, top + 6, 4, 1, lo)
  cw_pixel(cx, top + 5, rgb(214, 214, 226))

  # Rear bumper with license plate on top
  cw_fill_rect(cx - 8, top + 7, 17, 2, bumper)
  cw_fill_rect(cx - 8, top + 7, 17, 1, bumper_hi)
  cw_fill_rect(cx - 2, top + 7, 5, 2, plate)
  cw_pixel(cx - 1, top + 8, rgb(120, 112, 104))
  cw_pixel(cx + 1, top + 8, rgb(120, 112, 104))

  # Lower valance and underbody shadow
  cw_fill_rect(cx - 7, top + 9, 15, 1, lo)
  cw_pixel(cx - 4, top + 9, tire)
  cw_pixel(cx + 4, top + 9, tire)
  cw_fill_rect(cx - 8, top + 10, 17, 1, rgb(22, 22, 30))
end

def draw_hud(now)
  var ss = cw_second()
  var hh = cw_hour()
  var mm = cw_minute()

  # Top arcade HUD bar
  var bar = rgb(10, 10, 24)
  var bar_hi = rgb(28, 30, 58)
  var yellow = rgb(255, 216, 64)
  var red = rgb(224, 44, 36)

  cw_fill_rect(0, 0, 64, HUD_H, bar)
  cw_fill_rect(0, 1, 64, 1, bar_hi)
  cw_fill_rect(0, HUD_H - 2, 64, 1, red)
  cw_fill_rect(0, HUD_H - 1, 64, 1, rgb(8, 8, 16))
  # Corner accents in classic red/yellow
  cw_pixel(1, 0, yellow)
  cw_pixel(62, 0, yellow)
  cw_pixel(1, HUD_H - 3, yellow)
  cw_pixel(62, HUD_H - 3, yellow)

  # Compact HH:MM at 1x scale (30 px wide), centered; colon blinks each second.
  var text = string.format("%02d %02d", hh, mm)
  if ss % 2 == 0
    text = string.format("%02d:%02d", hh, mm)
  end
  cw_text(18, 3, text, rgb(80, 54, 8), 1, bar)
  cw_text(17, 2, text, yellow, 1, bar)
end

def draw_dashboard(now)
  var t_sec = now / 1000.0
  var speed = int(210 + speed_factor * 80)
  var bg = rgb(18, 18, 28)
  var hi = rgb(64, 66, 84)
  var dim = rgb(40, 42, 56)

  cw_fill_rect(0, DASH_TOP, 64, 64 - DASH_TOP, bg)
  cw_fill_rect(0, DASH_TOP, 64, 1, hi)
  cw_fill_rect(0, DASH_TOP + 1, 64, 1, rgb(10, 10, 18))

  # Speed number (3 digits on the 1x font) at left
  cw_text(2, 57, string.format("%03d", speed), rgb(250, 226, 110), 1)

  # Speed bar: 10 blocks to the right of the digits
  var blocks = int((speed - 240) / 6)
  if blocks < 0
    blocks = 0
  elif blocks > 10
    blocks = 10
  end
  var i = 0
  while i < 10
    var bx = 22 + i * 4
    var col = dim
    if i < blocks
      if i < 4
        col = rgb(48, 208, 88)
      elif i < 7
        col = rgb(248, 208, 48)
      else
        col = rgb(240, 56, 40)
      end
    end
    cw_fill_rect(bx, 58, 3, 3, col)
    i = i + 1
  end

  # Pulsing nitro gauge along the bottom edge
  var ni = 0
  var sweep = int((0.5 + 0.5 * math.sin(t_sec * 2.6)) * 20.0)
  while ni < 20
    var nx = 2 + ni * 3
    var ncol = dim
    if ni <= sweep
      ncol = rgb(48, 144, 255)
      if ni <= sweep - 16
        ncol = rgb(168, 226, 255)
      end
    end
    cw_fill_rect(nx, 62, 2, 1, ncol)
    ni = ni + 1
  end
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  var t_sec = now / 1000.0

  # Engine surge: scroll speed and speedometer share one smooth factor.
  speed_factor = 0.78 + 0.34 * (0.5 + 0.5 * math.sin(t_sec * 0.85 + 0.4))
  scroll = scroll + (dt / 1000.0) * 5.4 * speed_factor

  # Winding road curve, clamped to [-1, 1]
  var curve = 0.65 * math.sin(t_sec * 0.42) + 0.35 * math.sin(t_sec * 0.17 + 1.3)
  if curve < -1.0
    curve = -1.0
  elif curve > 1.0
    curve = 1.0
  end

  var hours = cw_hour24() + cw_minute() / 60.0
  var pal = get_palette(hours)

  cw_clear(0x0000)
  draw_hud(now)
  draw_sky_and_mountains(pal, hours, now, curve)
  draw_road_and_ground(pal, curve, now)

  # Player car follows the curve near the bottom of the road, with a tiny
  # engine vibration and brake lights blinking in sync with the second.
  var car_x = 32 + int(curve * 5.0)
  var bounce = 0
  if int(t_sec * 24.0) % 2 == 0
    bounce = 1
  end
  var brake_on = (cw_second() % 4 == 0) && (now % 500 < 250)
  draw_car(car_x, 42 + bounce, brake_on)

  draw_dashboard(now)
end
