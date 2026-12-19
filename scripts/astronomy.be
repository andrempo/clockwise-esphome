# Astronomical clockface in Berry ("Relogio Astronomico").
#
# Top: slim observatory bezel with a tiny muted HH:MM (colon blinks each second).
# Sky: three-stop time-of-day gradient (night, dawn, day, sunset, dusk), a
# dotted celestial arc, sun by day and a phase-accurate-ish moon by night,
# plus gently twinkling stars once it is dark enough.
# Horizon: silhouetted rolling hills, a small observatory dome with a
# telescope and a window/slit that glow warm at night. The bottom strip
# (y=54..63) is only decorative ground so notifications can overlay it.

import math
import string

var PI = 3.14159265

var SKY_Y0 = 10
var SKY_Y1 = 50
var ARC_Y = 46.0
var ARC_H = 26.0

var sky_anchors = []
var sky_rows = []
var hill_far = []
var hill_near = []
var arc_x = []
var arc_y = []
var band_cols = []

var STAR_X = [
  6, 14, 22, 30, 38, 46, 54, 60, 3, 10, 18, 26, 34, 42, 50, 58,
  7, 16, 25, 33, 41, 48, 56, 12, 21, 29, 37, 44
]
var STAR_Y = [
  15, 18, 14, 20, 16, 19, 15, 22, 28, 32, 26, 35, 29, 24, 33, 30,
  40, 38, 42, 36, 41, 34, 39, 22, 30, 27, 37, 31
]

# Days before each month in a non-leap year (index 1 = January).
var MONTH_START = [0, 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]

# Days from the 2000-01-06 new moon reference to 2026-01-06.
var MOON_BASE_DAYS = 9497.0
var SYNODIC_MONTH = 29.53059




def setup()
  # Sky keyframes: [hour, top, mid, horizon, far hills, near hills]
  sky_anchors = [
    [0.0,  cw_rgb(2, 3, 12),     cw_rgb(6, 10, 28),     cw_rgb(14, 22, 52),   cw_rgb(12, 18, 40),  cw_rgb(4, 6, 18)],
    [4.5,  cw_rgb(2, 3, 12),     cw_rgb(6, 10, 28),     cw_rgb(14, 22, 52),   cw_rgb(12, 18, 40),  cw_rgb(4, 6, 18)],
    [5.5,  cw_rgb(8, 12, 34),    cw_rgb(34, 28, 72),    cw_rgb(110, 64, 98),  cw_rgb(38, 34, 72),  cw_rgb(14, 14, 34)],
    [6.25, cw_rgb(36, 56, 124),  cw_rgb(150, 92, 144),  cw_rgb(252, 150, 84), cw_rgb(78, 60, 104), cw_rgb(36, 26, 54)],
    [8.0,  cw_rgb(32, 104, 214), cw_rgb(92, 164, 240),  cw_rgb(186, 224, 252), cw_rgb(74, 112, 148), cw_rgb(30, 66, 86)],
    [12.5, cw_rgb(20, 96, 214),  cw_rgb(68, 154, 238),  cw_rgb(160, 214, 252), cw_rgb(64, 108, 146), cw_rgb(24, 64, 84)],
    [16.5, cw_rgb(28, 104, 214), cw_rgb(96, 168, 238),  cw_rgb(204, 224, 244), cw_rgb(76, 108, 136), cw_rgb(32, 64, 78)],
    [17.75, cw_rgb(44, 40, 116), cw_rgb(196, 98, 122),  cw_rgb(254, 156, 78), cw_rgb(86, 54, 92),  cw_rgb(40, 26, 50)],
    [19.25, cw_rgb(10, 12, 36),  cw_rgb(36, 32, 80),    cw_rgb(90, 58, 112),  cw_rgb(30, 26, 62),  cw_rgb(12, 10, 30)],
    [21.0, cw_rgb(2, 3, 12),     cw_rgb(6, 10, 28),     cw_rgb(14, 22, 52),   cw_rgb(12, 18, 40),  cw_rgb(4, 6, 18)],
    [24.0, cw_rgb(2, 3, 12),     cw_rgb(6, 10, 28),     cw_rgb(14, 22, 52),   cw_rgb(12, 18, 40),  cw_rgb(4, 6, 18)],
  ]

  # Precompute the hill silhouettes once.
  hill_far = []
  hill_near = []
  var x = 0
  while x < 64
    var fy = 45 + int(2.2 * math.sin(x * 0.11 + 0.4) + 1.1 * math.sin(x * 0.27 + 1.8))
    if fy < 42
      fy = 42
    elif fy > 49
      fy = 49
    end
    hill_far.push(fy)

    var ny = 49 + int(1.7 * math.sin(x * 0.16 + 3.0) + 0.8 * math.sin(x * 0.41 + 0.7))
    if ny < 47
      ny = 47
    elif ny > 53
      ny = 53
    end
    hill_near.push(ny)
    x = x + 1
  end

  # Dotted celestial arc guide, drawn every 2 px.
  arc_x = []
  arc_y = []
  var ax = 5
  while ax <= 59
    var f = (ax - 5) / real(54)
    var ay = int(math.floor(ARC_Y - math.sin(f * PI) * ARC_H + 0.5))
    arc_x.push(ax)
    arc_y.push(ay)
    ax = ax + 2
  end

  # Precompute the slim 9-row dark bezel at the top.
  band_cols = []
  var by = 0
  while by < 9
    band_cols.push(cw_lerp_color(cw_rgb(4, 5, 14), cw_rgb(12, 15, 32), by / real(8)))
    by = by + 1
  end

  cw_clear(0x0000)
end

def sky_color(y, top, mid, hor)
  var t = (y - SKY_Y0) / real(SKY_Y1 - SKY_Y0)
  if t <= 0.55
    return cw_lerp_color(top, mid, t / 0.55)
  end
  return cw_lerp_color(mid, hor, (t - 0.55) / 0.45)
end

def sky_at(y)
  var yy = y
  if yy < SKY_Y0
    yy = SKY_Y0
  elif yy > SKY_Y1
    yy = SKY_Y1
  end
  return sky_rows[yy - SKY_Y0]
end

def draw_sky(top, mid, hor)
  sky_rows = []
  var y = SKY_Y0
  while y <= SKY_Y1
    var c = sky_color(y, top, mid, hor)
    sky_rows.push(c)
    cw_fill_rect(0, y, 64, 1, c)
    y = y + 1
  end
end

def draw_arc()
  var i = 0
  var n = size(arc_x)
  while i < n
    var ay = arc_y[i]
    var c = cw_lerp_color(sky_at(ay), cw_rgb(255, 238, 196), 0.14)
    cw_pixel(arc_x[i], ay, c)
    i = i + 1
  end
end

def draw_stars(now, daylight)
  var intense = daylight < 0.25
  var i = 0
  var n = size(STAR_X)
  while i < n
    var ph = ((now / 130) + i * 37) % 13
    var col = 0
    if ph < 3
      if intense
        col = cw_rgb(255, 250, 232)
      else
        col = cw_rgb(180, 196, 232)
      end
    elif ph < 9
      if intense
        col = cw_rgb(196, 214, 255)
      else
        col = cw_rgb(120, 142, 196)
      end
    elif ph < 12
      if intense
        col = cw_rgb(104, 126, 184)
      end
    end
    if col != 0
      cw_pixel(STAR_X[i], STAR_Y[i], col)
    end
    i = i + 1
  end
end

def draw_sun(hours)
  if hours < 6.0 || hours >= 18.0
    return
  end
  var frac = (hours - 6.0) / 12.0
  var x = int(math.floor(5.0 + frac * 54.0 + 0.5))
  var y = int(math.floor(ARC_Y - math.sin(frac * PI) * ARC_H + 0.5))
  var glow = cw_lerp_color(sky_at(y), cw_rgb(255, 216, 120), 0.25)
  cw_fill_circle(x, y, 5, glow)
  cw_fill_circle(x, y, 4, cw_rgb(255, 196, 88))
  cw_fill_circle(x, y, 3, cw_rgb(255, 226, 120))
  cw_pixel(x - 1, y - 1, cw_rgb(255, 250, 214))
  cw_pixel(x, y - 2, cw_rgb(255, 246, 196))
  cw_pixel(x + 1, y - 1, cw_rgb(255, 244, 184))
end

def draw_moon(hours, phase)
  var mh = 0.0
  if hours < 6.0
    mh = hours + 6.0
  elif hours >= 18.0
    mh = hours - 18.0
  else
    return
  end
  var frac = mh / 12.0
  if frac < 0.0
    frac = 0.0
  elif frac > 1.0
    frac = 1.0
  end
  var mx = int(math.floor(5.0 + frac * 54.0 + 0.5))
  var my = int(math.floor(ARC_Y - math.sin(frac * PI) * ARC_H + 0.5))

  var glow1 = cw_lerp_color(sky_at(my), cw_rgb(160, 190, 255), 0.12)
  var glow2 = cw_lerp_color(sky_at(my), cw_rgb(170, 198, 255), 0.22)
  cw_fill_circle(mx, my, 6, glow1)
  cw_fill_circle(mx, my, 5, glow2)
  cw_fill_circle(mx, my, 4, cw_rgb(34, 42, 68))

  var cphi = math.cos(phase * 2.0 * PI)
  var waxing = phase < 0.5
  var full = phase > 0.48 && phase < 0.52
  var newmoon = phase < 0.02 || phase > 0.98

  var dy = -4
  while dy <= 4
    var half = math.sqrt(16.0 - dy * dy)
    var dx = -4
    while dx <= 4
      if dx * dx + dy * dy <= 16
        var lit = false
        if full
          lit = true
        elif !newmoon
          if waxing
            lit = dx > cphi * half
          else
            lit = dx < -cphi * half
          end
        end
        if lit
          var col = cw_rgb(248, 244, 224)
          if (dx == -1 && dy == -1) || (dx == 1 && dy == 1) || (dx == 0 && dy == 2)
            col = cw_rgb(204, 208, 200)
          end
          cw_pixel(mx + dx, my + dy, col)
        end
      end
      dx = dx + 1
    end
    dy = dy + 1
  end
end

def draw_hills(far_c, near_c)
  var x = 0
  while x < 64
    var fy = hill_far[x]
    cw_fill_rect(x, fy, 1, 54 - fy, far_c)
    var ny = hill_near[x]
    cw_fill_rect(x, ny, 1, 54 - ny, near_c)
    x = x + 1
  end
  # Decorative foreground ground (safe notification strip y=54..63).
  var dark = cw_scale_color(near_c, 0.45)
  var y = 54
  while y < 64
    var t = (y - 54) / 9.0
    cw_fill_rect(0, y, 64, 1, cw_lerp_color(near_c, dark, t))
    y = y + 1
  end
end

def draw_observatory(near_c, lamp_on)
  var obs = cw_scale_color(near_c, 0.55)
  # Dome and base wall
  cw_fill_circle(53, 46, 5, obs)
  cw_fill_rect(48, 46, 11, 7, obs)
  # Telescope tube poking out of the slit
  cw_line(53, 44, 59, 40, obs)
  cw_line(54, 45, 60, 41, obs)
  # Slit and small window
  var slit = cw_rgb(40, 52, 78)
  var win = cw_scale_color(obs, 1.5)
  if lamp_on
    slit = cw_rgb(255, 210, 120)
    win = cw_rgb(255, 196, 96)
  end
  cw_fill_rect(52, 42, 2, 4, slit)
  cw_fill_rect(50, 48, 2, 2, win)
  cw_fill_rect(47, 52, 13, 1, cw_scale_color(obs, 0.7))
end

def draw_sparkle(cx, cy)
  cw_pixel(cx, cy, cw_rgb(214, 182, 102))
  var d = cw_rgb(116, 96, 54)
  cw_pixel(cx - 1, cy, d)
  cw_pixel(cx + 1, cy, d)
  cw_pixel(cx, cy - 1, d)
  cw_pixel(cx, cy + 1, d)
end

# Bold 5x7 gilded digits for the celestial time band.
var ASTRO_DIGITS = [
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

def draw_astro_digit(x, y, d, col, shadow)
  var rows = ASTRO_DIGITS[d]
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

def draw_time_panel(hh, mm, ss)
  var y = 0
  while y < 9
    cw_fill_rect(0, y, 64, 1, band_cols[y])
    y = y + 1
  end
  cw_fill_rect(0, 9, 64, 1, cw_rgb(78, 65, 36))

  draw_sparkle(9, 4)
  draw_sparkle(54, 4)

  var gold = cw_rgb(236, 218, 168)
  var shadow = cw_rgb(84, 66, 38)
  draw_astro_digit(19, 1, int(hh / 10), gold, shadow)
  draw_astro_digit(25, 1, hh % 10, gold, shadow)
  var ccol = cw_rgb(96, 78, 48)
  if ss % 2 == 0
    ccol = gold
  end
  cw_fill_rect(31, 2, 2, 2, ccol)
  cw_fill_rect(31, 5, 2, 2, ccol)
  draw_astro_digit(34, 1, int(mm / 10), gold, shadow)
  draw_astro_digit(40, 1, mm % 10, gold, shadow)
end

def moon_phase(hours)
  var month = cw_month()
  if month < 1 || month > 12
    month = 1
  end
  var day = cw_day()
  if day < 1
    day = 1
  end
  var doy = MONTH_START[month] + day
  var days = MOON_BASE_DAYS + (doy - 6) + hours / 24.0
  var cycles = days / SYNODIC_MONTH
  return cycles - math.floor(cycles)
end

def update()
  var now = cw_millis()
  var hh = cw_hour()
  var mm = cw_minute()
  var ss = cw_second()
  var hours = cw_hour24() + mm / 60.0 + ss / 3600.0

  # Interpolate the time-of-day palette.
  var top = sky_anchors[0][1]
  var mid = sky_anchors[0][2]
  var hor = sky_anchors[0][3]
  var far_c = sky_anchors[0][4]
  var near_c = sky_anchors[0][5]
  var n = size(sky_anchors)
  var i = 0
  while i < n - 1
    var a = sky_anchors[i]
    var b = sky_anchors[i + 1]
    if hours >= a[0] && hours <= b[0]
      var t = (hours - a[0]) / (b[0] - a[0])
      top = cw_lerp_color(a[1], b[1], t)
      mid = cw_lerp_color(a[2], b[2], t)
      hor = cw_lerp_color(a[3], b[3], t)
      far_c = cw_lerp_color(a[4], b[4], t)
      near_c = cw_lerp_color(a[5], b[5], t)
      break
    end
    i = i + 1
  end

  # 0 at deep night, 1 in full daylight.
  var daylight = 0.0
  if hours >= 5.0 && hours < 7.0
    daylight = (hours - 5.0) / 2.0
  elif hours >= 7.0 && hours < 17.0
    daylight = 1.0
  elif hours >= 17.0 && hours < 19.5
    daylight = 1.0 - (hours - 17.0) / 2.5
  end

  draw_sky(top, mid, hor)
  draw_arc()
  if daylight < 0.55
    draw_stars(now, daylight)
  end
  draw_sun(hours)
  draw_moon(hours, moon_phase(hours))
  draw_hills(far_c, near_c)
  draw_observatory(near_c, daylight < 0.5)
  draw_time_panel(hh, mm, ss)
end
