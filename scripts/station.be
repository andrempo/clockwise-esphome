# Train Station clockface in Berry.
#
# Top: departure board with big amber LED HH:MM (colon blinks every second).
# Middle: time-of-day sky gradient, sun/moon arc, twinkling stars, hills and a
# small station house whose windows light up at dusk.
# Bottom: platform with lamp post and bench, plus a steam train crossing the
# screen once per minute (locomotive + two passenger cars, rotating wheels and
# drifting smoke). Train position follows the seconds within the minute.

import math
import string

var PI = 3.14159265

var last_ms = 0
var train_t = 0.0
var sky_anchors = []
var hill_far = []
var hill_near = []

var STAR_X = [
  4, 12, 20, 27, 35, 43, 51, 59, 8, 16, 24, 31, 39, 47, 55, 62,
  5, 14, 23, 33, 42, 50, 58, 11, 29, 45
]
var STAR_Y = [
  1, 3, 0, 2, 1, 3, 0, 2, 1, 3, 0, 2, 1, 3, 0, 2,
  27, 31, 25, 34, 29, 26, 33, 30, 36, 28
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

def scale_color(c, f)
  var r = int(((c >> 11) & 0x1F) * f)
  var g = int(((c >> 5) & 0x3F) * f)
  var b = int((c & 0x1F) * f)
  if r > 31
    r = 31
  end
  if g > 63
    g = 63
  end
  if b > 31
    b = 31
  end
  return (r << 11) | (g << 5) | b
end

def setup()
  last_ms = cw_millis()
  train_t = cw_second() / real(60)
  if train_t < 0.0 || train_t >= 1.0
    train_t = 0.0
  end

  # Sky keyframes: [hour, top, bottom, far hills, near hills]
  sky_anchors = [
    [0.0,  rgb(4, 6, 24),     rgb(12, 16, 48),    rgb(10, 14, 34),  rgb(4, 6, 18)],
    [5.0,  rgb(4, 6, 24),     rgb(12, 16, 48),    rgb(10, 14, 34),  rgb(4, 6, 18)],
    [6.5,  rgb(38, 32, 88),   rgb(224, 120, 74),  rgb(70, 52, 86),  rgb(32, 26, 48)],
    [9.0,  rgb(38, 120, 224), rgb(140, 202, 255), rgb(96, 152, 150), rgb(54, 110, 72)],
    [16.0, rgb(38, 120, 224), rgb(140, 202, 255), rgb(96, 152, 150), rgb(54, 110, 72)],
    [17.5, rgb(54, 42, 112),  rgb(240, 128, 64),  rgb(88, 58, 88),  rgb(38, 28, 48)],
    [19.0, rgb(12, 14, 40),   rgb(48, 32, 66),    rgb(16, 16, 36),  rgb(8, 8, 22)],
    [21.0, rgb(4, 6, 24),     rgb(12, 16, 48),    rgb(10, 14, 34),  rgb(4, 6, 18)],
    [24.0, rgb(4, 6, 24),     rgb(12, 16, 48),    rgb(10, 14, 34),  rgb(4, 6, 18)],
  ]

  # Precompute hill silhouettes once
  hill_far = []
  hill_near = []
  var x = 0
  while x < 64
    var fy = 37 + int(2.5 * math.sin(x * 0.13 + 0.6) + 1.2 * math.sin(x * 0.31 + 2.0))
    if fy < 33
      fy = 33
    elif fy > 41
      fy = 41
    end
    hill_far.push(fy)
    var ny = 40 + int(2.0 * math.sin(x * 0.19 + 3.1) + 1.0 * math.sin(x * 0.47 + 0.4))
    if ny < 38
      ny = 38
    elif ny > 43
      ny = 43
    end
    hill_near.push(ny)
    x = x + 1
  end

  cw_clear(0x0000)
end

def draw_sky(top, bot, daylight, now)
  var y = 0
  while y <= 43
    cw_fill_rect(0, y, 64, 1, lerp_color(top, bot, y / real(43)))
    y = y + 1
  end

  if daylight < 0.45
    var i = 0
    var n = size(STAR_X)
    while i < n
      if ((now / 220) + i * 37) % 9 != 0
        var col = rgb(235, 240, 255)
        if i % 3 == 0
          col = rgb(180, 196, 255)
        end
        cw_pixel(STAR_X[i], STAR_Y[i], col)
      end
      i = i + 1
    end
  end
end

def draw_sun_moon(hours)
  if hours > 5.5 && hours < 18.5
    var frac = (hours - 5.5) / 13.0
    var x = 5 + int(frac * 54.0)
    var y = 39 - int(math.sin(frac * PI) * 12.0)
    cw_fill_circle(x, y, 3, rgb(255, 224, 110))
    cw_pixel(x, y, rgb(255, 252, 228))
    cw_pixel(x + 1, y - 1, rgb(255, 246, 190))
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
    var x = 5 + int(frac * 54.0)
    var y = 39 - int(math.sin(frac * PI) * 12.0)
    cw_fill_circle(x, y, 3, rgb(218, 228, 255))
    cw_pixel(x - 1, y - 1, rgb(176, 190, 226))
    cw_pixel(x + 1, y + 1, rgb(176, 190, 226))
    cw_pixel(x, y + 2, rgb(190, 202, 234))
  end
end

def draw_hills(far_c, near_c)
  var x = 0
  while x < 64
    var fy = hill_far[x]
    cw_fill_rect(x, fy, 1, 44 - fy, far_c)
    var ny = hill_near[x]
    cw_fill_rect(x, ny, 1, 44 - ny, near_c)
    x = x + 1
  end
end

def draw_station(daylight, lamp_on)
  var wall = lerp_color(rgb(54, 44, 52), rgb(154, 104, 80), daylight)
  var roof = lerp_color(rgb(40, 28, 42), rgb(132, 58, 56), daylight)

  # Roof triangle (peak x=10, y=26; base y=32 spanning x=0..20)
  var y = 26
  while y <= 32
    var half = (y - 26) * 10 / 6
    cw_fill_rect(10 - half, y, 2 * half + 1, 1, roof)
    y = y + 1
  end
  cw_fill_rect(0, 32, 21, 1, scale_color(roof, 0.7))

  # Walls
  cw_fill_rect(1, 33, 19, 11, wall)
  var brick = scale_color(wall, 0.84)
  cw_fill_rect(1, 36, 19, 1, brick)
  cw_fill_rect(1, 40, 19, 1, brick)
  cw_fill_rect(1, 43, 19, 1, scale_color(wall, 0.68))

  # Windows (lit warm at night, dark glass by day)
  var frame = scale_color(wall, 0.55)
  var glass = rgb(56, 74, 104)
  if lamp_on
    glass = rgb(255, 214, 120)
  end
  var wins = [3, 12]
  var i = 0
  while i < 2
    var wx = wins[i]
    cw_fill_rect(wx, 34, 6, 6, frame)
    cw_fill_rect(wx + 1, 35, 4, 4, glass)
    cw_fill_rect(wx + 3, 35, 1, 4, frame)
    cw_fill_rect(wx + 1, 36, 4, 1, frame)
    i = i + 1
  end

  # Door
  var door = lerp_color(rgb(34, 26, 30), rgb(86, 58, 44), daylight)
  cw_fill_rect(8, 38, 3, 6, door)
  cw_pixel(10, 41, rgb(214, 178, 92))
end

def draw_platform(daylight, lamp_on)
  var stone = lerp_color(rgb(74, 74, 86), rgb(162, 158, 148), daylight)
  var highlight = lerp_color(rgb(100, 100, 112), rgb(192, 188, 178), daylight)
  var yellow = lerp_color(rgb(150, 126, 46), rgb(230, 198, 70), daylight)
  var ballast = lerp_color(rgb(26, 26, 36), rgb(66, 58, 54), daylight)

  # Platform slab (rows 44..49)
  cw_fill_rect(0, 44, 64, 6, stone)
  cw_fill_rect(0, 44, 64, 1, highlight)
  cw_fill_rect(0, 46, 64, 1, yellow)
  cw_fill_rect(0, 49, 64, 1, scale_color(stone, 0.55))

  # Ground / ballast (rows 50..63)
  cw_fill_rect(0, 50, 64, 14, ballast)
  var speck = scale_color(ballast, 1.25)
  var y = 51
  while y < 64
    var x = (y * 5) % 11
    while x < 64
      cw_pixel(x, y, speck)
      x = x + 11
    end
    y = y + 2
  end
  var sleeper = scale_color(ballast, 0.55)
  var sx = 2
  while sx < 64
    cw_fill_rect(sx, 61, 3, 3, sleeper)
    sx = sx + 10
  end
  # Rail
  var rail = lerp_color(rgb(96, 100, 112), rgb(176, 180, 190), daylight)
  cw_fill_rect(0, 60, 64, 1, rail)
  cw_fill_rect(0, 61, 64, 1, scale_color(rail, 0.45))

  # Bench on the platform
  var wood = lerp_color(rgb(48, 34, 34), rgb(122, 82, 52), daylight)
  cw_fill_rect(28, 38, 10, 2, wood)
  cw_fill_rect(27, 40, 12, 1, wood)
  cw_fill_rect(28, 41, 1, 3, scale_color(wood, 0.7))
  cw_fill_rect(37, 41, 1, 3, scale_color(wood, 0.7))

  # Lamp post on the right
  var steel = lerp_color(rgb(30, 32, 42), rgb(70, 72, 80), daylight)
  cw_fill_rect(54, 29, 1, 15, steel)
  cw_fill_rect(52, 42, 5, 2, steel)
  cw_fill_rect(52, 26, 5, 2, steel)
  var lamp = rgb(110, 116, 124)
  if lamp_on
    lamp = rgb(255, 226, 132)
  end
  cw_fill_rect(53, 28, 3, 1, lamp)
  if lamp_on
    var glow = rgb(170, 132, 62)
    cw_pixel(50, 27, glow)
    cw_pixel(51, 25, glow)
    cw_pixel(53, 24, glow)
    cw_pixel(56, 24, glow)
    cw_pixel(57, 26, glow)
    cw_pixel(58, 28, glow)
  end
end

def draw_board(hh, mm, ss)
  var outer = rgb(26, 38, 38)
  var inner = rgb(14, 12, 10)
  var amber = rgb(255, 172, 36)

  # Hanger rods
  cw_fill_rect(6, 3, 2, 2, outer)
  cw_fill_rect(56, 3, 2, 2, outer)

  # Board frame (full width)
  cw_fill_rect(0, 5, 64, 20, outer)
  cw_fill_rect(0, 5, 64, 1, rgb(74, 96, 92))
  cw_fill_rect(0, 6, 1, 19, rgb(52, 70, 68))
  cw_fill_rect(0, 24, 64, 1, rgb(12, 18, 18))
  cw_fill_rect(63, 6, 1, 19, rgb(18, 26, 26))

  # Inner LED panel
  cw_fill_rect(1, 7, 62, 17, inner)
  cw_pixel(1, 6, rgb(120, 92, 40))
  cw_pixel(62, 6, rgb(120, 92, 40))
  cw_pixel(1, 23, rgb(120, 92, 40))
  cw_pixel(62, 23, rgb(120, 92, 40))

  # HH:MM on the built-in 5x7 font, 2x scale (60px wide, opaque bg)
  var text = string.format("%02d %02d", hh, mm)
  if ss % 2 == 0
    text = string.format("%02d:%02d", hh, mm)
  end
  cw_text(2, 8, text, amber, 2, inner)
end

def draw_wheel(cx, cy, r, phase)
  cw_fill_circle(cx, cy, r, rgb(26, 26, 34))
  var spoke = rgb(148, 152, 166)
  var axis = 0
  while axis < 2
    var a = phase + axis * (PI / 2.0)
    var ca = math.cos(a)
    var sa = math.sin(a)
    var k = 1
    while k < r
      var px = cx + int(math.floor(ca * k + 0.5))
      var py = cy + int(math.floor(sa * k + 0.5))
      cw_pixel(px, py, spoke)
      k = k + 1
    end
    axis = axis + 1
  end
  cw_pixel(cx, cy, rgb(224, 224, 234))
end

def draw_locomotive(x, phase, lit)
  var body = rgb(196, 66, 44)
  var body_light = rgb(230, 104, 66)
  var body_dark = rgb(124, 38, 34)
  var steel = rgb(56, 56, 66)
  var steel_light = rgb(122, 124, 138)
  var roof = rgb(48, 42, 52)
  var gold = rgb(214, 166, 72)
  var glass = rgb(70, 92, 124)
  if lit
    glass = rgb(255, 214, 120)
  end

  # Cowcatcher (front, facing right)
  var i = 0
  while i < 3
    cw_fill_rect(x + 22 + i, 55 - i, 4 - i, 1, body_dark)
    i = i + 1
  end

  # Boiler
  cw_fill_rect(x + 8, 47, 14, 9, body)
  cw_fill_rect(x + 8, 47, 14, 1, body_light)
  cw_fill_rect(x + 8, 55, 14, 1, body_dark)
  cw_fill_rect(x + 12, 48, 1, 7, body_dark)
  cw_fill_rect(x + 17, 48, 1, 7, body_dark)
  cw_fill_rect(x + 8, 54, 14, 1, gold)

  # Cab
  cw_fill_rect(x, 46, 8, 10, body)
  cw_fill_rect(x, 46, 8, 1, body_light)
  cw_fill_rect(x, 55, 8, 1, body_dark)
  cw_fill_rect(x, 54, 8, 1, gold)
  cw_fill_rect(x - 1, 44, 10, 2, roof)
  cw_fill_rect(x + 1, 47, 6, 6, body_dark)
  cw_fill_rect(x + 2, 48, 4, 4, glass)

  # Smokestack
  cw_fill_rect(x + 17, 44, 4, 3, steel)
  cw_fill_rect(x + 16, 43, 6, 1, steel_light)

  # Headlight + beam at night
  var head = rgb(190, 194, 200)
  if lit
    head = rgb(255, 236, 150)
  end
  cw_fill_rect(x + 20, 49, 2, 2, head)
  if lit
    var beam = rgb(190, 158, 78)
    cw_pixel(x + 22, 49, beam)
    cw_pixel(x + 23, 49, beam)
    cw_pixel(x + 24, 50, beam)
  end

  # Wheels: two coupled drivers + small front wheel
  draw_wheel(x + 7, 55, 4, phase)
  draw_wheel(x + 16, 55, 4, phase)
  draw_wheel(x + 21, 57, 2, phase * 2.0)
end

def draw_car(x, phase, lit)
  var body = rgb(48, 112, 124)
  var body_light = rgb(78, 152, 162)
  var body_dark = rgb(28, 68, 84)
  var roof = rgb(58, 62, 74)
  var roof_light = rgb(96, 100, 114)
  var gold = rgb(214, 166, 72)
  var glass = rgb(74, 96, 128)
  if lit
    glass = rgb(255, 214, 120)
  end

  # Roof and body
  cw_fill_rect(x, 45, 16, 1, roof_light)
  cw_fill_rect(x, 46, 16, 1, roof)
  cw_fill_rect(x, 47, 16, 9, body)
  cw_fill_rect(x, 47, 16, 1, body_light)
  cw_fill_rect(x, 55, 16, 1, body_dark)
  cw_fill_rect(x, 54, 16, 1, gold)

  # Three lit windows
  var wx = [1, 6, 11]
  var i = 0
  while i < 3
    cw_fill_rect(x + wx[i], 49, 3, 3, glass)
    i = i + 1
  end

  # Wheels
  draw_wheel(x + 4, 57, 2, phase)
  draw_wheel(x + 12, 57, 2, phase)
end

def draw_smoke(stack_x, now)
  var base = (now % 100000) / real(1600)
  base = base - math.floor(base)
  var i = 0
  while i < 3
    var age = base + i * 0.333
    age = age - math.floor(age)
    if age <= 0.8
      var px = stack_x - int(age * 11.0) + int(math.floor(math.sin(age * 6.283 + i) * 1.5 + 0.5))
      var py = 41 - int(age * 12.0)
      var col = lerp_color(rgb(244, 246, 252), rgb(158, 164, 180), age)
      cw_pixel(px, py, col)
      if age > 0.15
        cw_pixel(px + 1, py, col)
        if age < 0.65
          cw_pixel(px, py - 1, col)
        end
      end
    end
    i = i + 1
  end
end

def draw_train(xf, lit, now)
  if xf > 64.0 || xf + 60.0 < 0.0
    return
  end
  var x = int(math.floor(xf))
  var dist = xf + 62.0
  var phase_big = dist / 4.0
  var phase_small = dist / 2.0

  draw_locomotive(x, phase_big, lit)
  if x + 18 > -14 && x + 18 < 78
    draw_smoke(x + 18, now)
  end

  # Couplers between cars
  cw_fill_rect(x + 24, 54, 2, 1, rgb(34, 34, 44))
  cw_fill_rect(x + 42, 54, 2, 1, rgb(34, 34, 44))

  draw_car(x + 26, phase_small, lit)
  draw_car(x + 44, phase_small, lit)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 500 || dt < 0
    dt = 33
  end
  last_ms = now

  var hh = cw_hour()
  var mm = cw_minute()
  var ss = cw_second()

  # Advance train smoothly, resyncing if it drifts from the RTC seconds
  var target = ss / real(60)
  var diff = target - train_t
  if diff > 0.5
    diff = diff - 1.0
  end
  if diff < -0.5
    diff = diff + 1.0
  end
  if diff < 0.0
    diff = -diff
  end
  if diff > 0.06
    train_t = target
  end
  train_t = train_t + dt / real(60000)
  if train_t >= 1.0
    train_t = train_t - 1.0
  end
  if train_t < 0.0
    train_t = train_t + 1.0
  end

  var hours = cw_hour24() + mm / 60.0 + ss / 3600.0

  # Interpolate sky palette anchors
  var top = sky_anchors[0][1]
  var bot = sky_anchors[0][2]
  var far_c = sky_anchors[0][3]
  var near_c = sky_anchors[0][4]
  var n = size(sky_anchors)
  var i = 0
  while i < n - 1
    var a = sky_anchors[i]
    var b = sky_anchors[i + 1]
    if hours >= a[0] && hours <= b[0]
      var t = (hours - a[0]) / (b[0] - a[0])
      top = lerp_color(a[1], b[1], t)
      bot = lerp_color(a[2], b[2], t)
      far_c = lerp_color(a[3], b[3], t)
      near_c = lerp_color(a[4], b[4], t)
      break
    end
    i = i + 1
  end

  # Daylight factor for station windows, train lights, stars
  var daylight = 0.0
  if hours >= 5.5 && hours < 7.5
    daylight = (hours - 5.5) / 2.0
  elif hours >= 7.5 && hours < 16.5
    daylight = 1.0
  elif hours >= 16.5 && hours < 19.0
    daylight = 1.0 - (hours - 16.5) / 2.5
  end

  var lamp_on = daylight < 0.5
  var train_x = -62.0 + train_t * 126.0

  draw_sky(top, bot, daylight, now)
  draw_sun_moon(hours)
  draw_hills(far_c, near_c)
  draw_station(daylight, lamp_on)
  draw_platform(daylight, lamp_on)
  draw_board(hh, mm, ss)
  draw_train(train_x, lamp_on, now)
end
