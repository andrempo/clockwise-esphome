# Rockfield clockface in Berry.
#
# Vector-arcade homage to the classic vector rock game: white wireframe ship and
# jagged asteroids on a black starfield, yellow laser shots, thruster flicker
# and particle explosions. The ship fires one shot every clock second. Big
# asteroids split into two smaller ones when hit; clearing the field starts a
# new, slightly faster wave.
#
# Top (y=2..8): compact HH:MM clock in the pixel font at 1x scale, centered;
# the colon blinks amber once per second. Gameplay stays in y=12..53 so the
# clock and the notification strip (y=54..63) remain clean.

import math
import string

var PI = 3.14159265
var TWO_PI = 6.2831853

# RGB565 palette
var C_BLACK = 0x0000
var C_CLOCK = 0xFFFF
var C_COLON = 0xFDA5        # amber
var C_COLON_DIM = 0x6A21    # dim amber
var C_SHIP = 0xEFFE         # cool white
var C_FLAME1 = 0xFC03       # orange
var C_FLAME2 = 0xFEEA       # warm yellow
var C_BULLET = 0xFEEA       # yellow
var C_BULLET_HEAD = 0xFFFF
var C_EXP_DIM = 0xCA23      # deep orange ember

var STAR_COLORS = [0x29A9, 0x5B70, 0xDF5F]  # dim, mid, bright
var AST_COLORS = [0x9577, 0x6C33]           # big: two variants
var AST_MED_COLORS = [0xB5B4, 0x9577]       # medium
var EXP_COLORS = [0xFFFF, 0xFF2F, 0xFCA5, 0xCA23]

var shapes = []        # shapes[kind][variant] = flat [x0,y0,x1,y1,...] unit coords
var asteroids = []     # [x, y, vx, vy, r, rot, vr, kind, variant]
var bullets = []       # [x, y, vx, vy, life]
var particles = []     # [x, y, vx, vy, life, max_life, color]
var stars = []         # [x, y, period_ms, phase]

var FIELD_TOP = 12.0
var FIELD_BOTTOM = 53.0

var last_ms = 0
var ship_t = 0.0
var last_sec = 0
var wave = 1
var wave_timer = 0.0

def spawn_asteroid(kind, x, y, vx, vy, r)
  var variant = cw_random(2)
  var rot = cw_random(628) / 100.0
  var vr = (cw_random(100) - 50) / 50.0
  if kind == 0
    vr = vr * 0.55
    if vr > -0.16 && vr < 0.16
      if vr < 0.0
        vr = -0.18
      else
        vr = 0.18
      end
    end
  else
    vr = vr * 1.4
    if vr > -0.25 && vr < 0.25
      if vr < 0.0
        vr = -0.28
      else
        vr = 0.28
      end
    end
  end
  asteroids.push([x, y, vx, vy, r, rot, vr, kind, variant])
end

def spawn_wave(cnt)
  var i = 0
  while i < cnt
    var r = 6.3 + cw_random(8) / 10.0
    var margin = r + 1.0
    var x = margin + cw_random(int(65.0 - 2.0 * margin))
    var y = FIELD_TOP + margin + cw_random(int(FIELD_BOTTOM - FIELD_TOP - 2.0 * margin))
    var ang = cw_random(628) / 100.0
    var sp = 5.0 + cw_random(60) / 10.0 + (wave - 1) * 0.7
    spawn_asteroid(0, x, y, math.cos(ang) * sp, math.sin(ang) * sp, r)
    i = i + 1
  end
end

def add_explosion(cx, cy, count)
  var i = 0
  while i < count
    var ang = TWO_PI * i / count + cw_random(35) / 100.0
    var sp = 16.0 + cw_random(28)
    var life = 0.35 + cw_random(38) / 100.0
    var col = EXP_COLORS[cw_random(4)]
    particles.push([cx, cy, math.cos(ang) * sp, math.sin(ang) * sp, life, life, col])
    i = i + 1
  end
end

def hit_asteroid(idx)
  var a = asteroids[idx]
  var cx = a[0]
  var cy = a[1]
  var vx = a[2]
  var vy = a[3]
  var kind = a[7]
  asteroids.remove(idx)

  if kind == 0
    add_explosion(cx, cy, 12)
    # Split into two medium asteroids angled away from the parent's velocity.
    var ca = math.cos(0.8)
    var sa = math.sin(0.8)
    var boost = 1.35
    var vx1 = (vx * ca - vy * sa) * boost
    var vy1 = (vx * sa + vy * ca) * boost
    var vx2 = (vx * ca + vy * sa) * boost
    var vy2 = (-vx * sa + vy * ca) * boost
    spawn_asteroid(1, cx - 1.0, cy, vx1, vy1, 3.6 + cw_random(4) / 10.0)
    spawn_asteroid(1, cx + 1.0, cy, vx2, vy2, 3.6 + cw_random(4) / 10.0)
  else
    add_explosion(cx, cy, 9)
  end
end

def draw_stars(now)
  var i = 0
  while i < size(stars)
    var s = stars[i]
    var tw = (int(now / s[2]) + s[3]) % 5
    var col = STAR_COLORS[0]
    if tw == 0
      col = STAR_COLORS[2]
    elif tw == 1 || tw == 3
      col = STAR_COLORS[1]
    end
    cw_pixel(s[0], s[1], col)
    i = i + 1
  end
end

def draw_asteroids()
  var i = 0
  while i < size(asteroids)
    var a = asteroids[i]
    var pts = shapes[a[7]][a[8]]
    var n = size(pts) / 2
    var ca = math.cos(a[5])
    var sa = math.sin(a[5])
    var r = a[4]
    var cx = a[0]
    var cy = a[1]
    var col = AST_MED_COLORS[a[8]]
    if a[7] == 0
      col = AST_COLORS[a[8]]
    end

    var px0 = 0.0
    var py0 = 0.0
    var j = 0
    while j < n
      var lx = pts[j * 2] * r
      var ly = pts[j * 2 + 1] * r
      var x = cx + lx * ca - ly * sa
      var y = cy + lx * sa + ly * ca
      if j > 0
        cw_line(px0, py0, x, y, col)
      end
      px0 = x
      py0 = y
      j = j + 1
    end
    # Close the polygon
    var lx0 = pts[0] * r
    var ly0 = pts[1] * r
    cw_line(px0, py0, cx + lx0 * ca - ly0 * sa, cy + lx0 * sa + ly0 * ca, col)
    i = i + 1
  end
end

def draw_ship(sx, sy, sca, ssa)
  if sx < -8.0 || sx > 72.0
    return
  end
  # Classic chevron-nosed Asteroids ship, pointing along +x in local coords.
  var px = [
    sx + 7.0 * sca,
    sx - 5.0 * sca - (-4.0) * ssa,
    sx - 3.0 * sca,
    sx - 5.0 * sca - 4.0 * ssa
  ]
  var py = [
    sy + 7.0 * ssa,
    sy - 5.0 * ssa + (-4.0) * sca,
    sy - 3.0 * ssa,
    sy - 5.0 * ssa + 4.0 * sca
  ]
  cw_line(px[0], py[0], px[1], py[1], C_SHIP)
  cw_line(px[1], py[1], px[2], py[2], C_SHIP)
  cw_line(px[2], py[2], px[3], py[3], C_SHIP)
  cw_line(px[3], py[3], px[0], py[0], C_SHIP)

  # Flickering exhaust from the rear notch.
  var flick = 2.0 + 2.5 * (0.5 + 0.5 * math.sin(ship_t * 43.0))
  var tipx = sx + (-3.0 - flick) * sca - 0.0 * ssa
  var tipy = sy + (-3.0 - flick) * ssa + 0.0 * sca
  var b1x = sx + (-4.0) * sca - (-1.6) * ssa
  var b1y = sy + (-4.0) * ssa + (-1.6) * sca
  var b2x = sx + (-4.0) * sca - 1.6 * ssa
  var b2y = sy + (-4.0) * ssa + 1.6 * sca
  var fcol = C_FLAME1
  if flick > 3.2
    fcol = C_FLAME2
  end
  cw_line(b1x, b1y, tipx, tipy, fcol)
  cw_line(b2x, b2y, tipx, tipy, fcol)
end

def draw_bullets()
  var i = 0
  while i < size(bullets)
    var b = bullets[i]
    var tx = b[0] - b[2] * 0.045
    var ty = b[1] - b[3] * 0.045
    cw_line(tx, ty, b[0], b[1], C_BULLET)
    cw_pixel(b[0], b[1], C_BULLET_HEAD)
    i = i + 1
  end
end

def draw_particles()
  var i = 0
  while i < size(particles)
    var p = particles[i]
    var col = p[6]
    if p[4] < p[5] * 0.35
      col = C_EXP_DIM
    end
    cw_pixel(p[0], p[1], col)
    i = i + 1
  end
end

# Vector-CRT wireframe digits: 1px line strokes in a 5x9 glyph box.
var VEC_DIGITS = [
  # 0: octagonal loop
  [[1,0,3,0],[3,0,4,1],[4,1,4,7],[4,7,3,8],[3,8,1,8],[1,8,0,7],[0,7,0,1],[0,1,1,0]],
  # 1: flag, stem, base
  [[0,2,2,0],[2,0,2,8],[1,8,3,8]],
  # 2: angular zig-zag
  [[0,0,4,0],[4,0,4,3],[4,3,0,7],[0,7,0,8],[0,8,4,8]],
  # 3: right spine with top/mid/bottom bars
  [[0,0,4,0],[4,0,4,8],[4,8,0,8],[4,4,0,4]],
  # 4: left upper, crossbar, right spine
  [[0,0,0,4],[0,4,4,4],[4,0,4,8]],
  # 5: top-left hook and bottom-right sweep
  [[4,0,0,0],[0,0,0,4],[0,4,4,4],[4,4,4,8],[4,8,0,8]],
  # 6: top hook, left spine, lower loop
  [[4,0,0,0],[0,0,0,8],[0,8,4,8],[4,8,4,4],[4,4,0,4]],
  # 7: top bar and long diagonal
  [[0,0,4,0],[4,0,1,8]],
  # 8: octagonal loop plus middle bar
  [[1,0,3,0],[3,0,4,1],[4,1,4,7],[4,7,3,8],[3,8,1,8],[1,8,0,7],[0,7,0,1],[0,1,1,0],[0,4,4,4]],
  # 9: top loop, right spine, bottom bar
  [[4,0,0,0],[0,0,0,4],[0,4,4,4],[4,0,4,8],[4,8,0,8]]
]

def draw_vec_digit(x, y, d, col)
  var segs = VEC_DIGITS[d]
  var i = 0
  while i < size(segs)
    var s = segs[i]
    cw_line(x + s[0], y + s[1], x + s[2], y + s[3], col)
    i = i + 1
  end
end

def draw_time()
  var hh = cw_hour()
  var mm = cw_minute()
  var ss = cw_second()
  var vcol = C_SHIP
  draw_vec_digit(17, 2, int(hh / 10), vcol)
  draw_vec_digit(24, 2, hh % 10, vcol)
  var ccol = C_COLON_DIM
  if (ss % 2) == 0
    ccol = C_COLON
  end
  cw_fill_rect(31, 4, 2, 2, ccol)
  cw_fill_rect(31, 7, 2, 2, ccol)
  draw_vec_digit(35, 2, int(mm / 10), vcol)
  draw_vec_digit(42, 2, mm % 10, vcol)
end

def setup()
  last_ms = cw_millis()
  ship_t = 0.0
  last_sec = cw_second()
  wave = 1
  wave_timer = 0.0
  asteroids = []
  bullets = []
  particles = []

  # Irregular wireframe asteroid shapes: 2 shape variants per size class.
  # kind 0 = big (9 vertices), kind 1 = medium (7 vertices).
  shapes = []
  var counts = [9, 7]
  var k = 0
  while k < 2
    var variants = []
    var v = 0
    while v < 2
      var n = counts[k]
      var pts = []
      var i = 0
      while i < n
        var a = TWO_PI * i / n + (cw_random(30) - 15) / 100.0
        var f = 0.68 + cw_random(33) / 100.0
        pts.push(math.cos(a) * f)
        pts.push(math.sin(a) * f)
        i = i + 1
      end
      variants.push(pts)
      v = v + 1
    end
    shapes.push(variants)
    k = k + 1
  end

  # Sparse starfield, only inside the play field (never over the clock or
  # the notification strip).
  stars = []
  var i = 0
  while i < 34
    var sx = cw_random(64)
    var sy = int(FIELD_TOP) + cw_random(int(FIELD_BOTTOM - FIELD_TOP + 1.0))
    stars.push([sx, sy, 280 + cw_random(720), cw_random(7)])
    i = i + 1
  end

  spawn_wave(3)
  cw_clear(C_BLACK)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 250 || dt < 0
    dt = 33
  end
  last_ms = now
  var dts = dt / 1000.0
  ship_t = ship_t + dts

  # Ship drifts left-to-right along a gentle sine path, wrapping at the edges.
  var rawx = ship_t * 9.0 + 6.0
  var sx = rawx - int(rawx / 72.0) * 72.0 - 4.0
  var phase = ship_t * 0.55
  var sy = 37.0 + 7.0 * math.sin(phase)
  var sang = 0.45 * math.cos(phase)
  var sca = math.cos(sang)
  var ssa = math.sin(sang)

  # One laser shot per clock second.
  var sec = cw_second()
  if sec != last_sec
    last_sec = sec
    if sx > 1.0 && sx < 63.0
      var nx = sx + sca * 7.0
      var ny = sy + ssa * 7.0
      if ny >= FIELD_TOP && ny <= FIELD_BOTTOM
        bullets.push([nx, ny, sca * 48.0, ssa * 48.0, 1.6])
      end
    end
  end

  # Bullets: advance, wrap horizontally, expire or hit an asteroid.
  var i = 0
  while i < size(bullets)
    var b = bullets[i]
    b[0] = b[0] + b[2] * dts
    b[1] = b[1] + b[3] * dts
    b[4] = b[4] - dts
    if b[0] < 0.0
      b[0] = b[0] + 64.0
    elif b[0] >= 64.0
      b[0] = b[0] - 64.0
    end
    if b[1] < FIELD_TOP - 1.0 || b[1] > FIELD_BOTTOM + 0.5 || b[4] <= 0.0
      bullets.remove(i)
    else
      var hit = -1
      var j = 0
      while j < size(asteroids)
        var a = asteroids[j]
        var dx = b[0] - a[0]
        var dy = b[1] - a[1]
        var rr = a[4] * 0.95
        if dx * dx + dy * dy <= rr * rr
          hit = j
          break
        end
        j = j + 1
      end
      if hit >= 0
        hit_asteroid(hit)
        bullets.remove(i)
      else
        i = i + 1
      end
    end
  end

  # Asteroids: drift, spin, bounce inside the play field.
  i = 0
  while i < size(asteroids)
    var a = asteroids[i]
    a[0] = a[0] + a[2] * dts
    a[1] = a[1] + a[3] * dts
    a[5] = a[5] + a[6] * dts
    if a[5] > TWO_PI
      a[5] = a[5] - TWO_PI
    elif a[5] < 0.0
      a[5] = a[5] + TWO_PI
    end
    var rr = a[4] + 0.5
    if a[0] < rr
      a[0] = rr
      if a[2] < 0.0
        a[2] = -a[2]
      end
    elif a[0] > 64.0 - rr
      a[0] = 64.0 - rr
      if a[2] > 0.0
        a[2] = -a[2]
      end
    end
    if a[1] < FIELD_TOP + rr
      a[1] = FIELD_TOP + rr
      if a[3] < 0.0
        a[3] = -a[3]
      end
    elif a[1] > FIELD_BOTTOM - rr
      a[1] = FIELD_BOTTOM - rr
      if a[3] > 0.0
        a[3] = -a[3]
      end
    end
    i = i + 1
  end

  # Explosion particles.
  i = 0
  while i < size(particles)
    var p = particles[i]
    p[0] = p[0] + p[2] * dts
    p[1] = p[1] + p[3] * dts
    p[4] = p[4] - dts
    if p[4] <= 0.0 || p[1] < FIELD_TOP - 1.0 || p[1] > 63.0 || p[0] < -2.0 || p[0] > 66.0
      particles.remove(i)
    else
      i = i + 1
    end
  end

  # Next wave once the field is clear.
  if size(asteroids) == 0
    if wave_timer <= 0.0
      wave_timer = 1.2
    end
    wave_timer = wave_timer - dts
    if wave_timer <= 0.0
      wave = wave + 1
      var cnt = 2 + wave
      if cnt > 5
        cnt = 5
      end
      spawn_wave(cnt)
      wave_timer = 0.0
    end
  end

  # Render
  cw_clear(C_BLACK)
  draw_stars(now)
  draw_asteroids()
  draw_ship(sx, sy, sca, ssa)
  draw_bullets()
  draw_particles()
  draw_time()
end
