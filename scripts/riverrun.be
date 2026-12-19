# River Run clockface in Berry.
#
# Classic river-shooter homage: a top-down jet races up a
# winding blue river between textured green banks, weaving to line up shots
# at helicopters, patrol boats and enemy jets. Red/white fuel depots refill
# the gauge, wooden bridges blow open right before the jet reaches them, and
# a slim arcade HUD at the top carries the clock (blinking colon). A compact
# FUEL gauge sits in the bottom dashboard; the notification strip covers only
# that decorative panel, never the clock.

import math
import string

var TWO_PI = 6.2831853

# Layout: HUD y=0..10, playfield y=11..53, dashboard/notification y=54..63.
var HUD_H = 11
var PLAY_TOP = 11
var PLAY_BOT = 53
var DASH_TOP = 54
var PLAY_H = 43
var PLAYER_Y = 47.0

# World scrolling: a repeating 220 px strip carries one fuel depot and one
# bridge, so the two landmarks alternate every ~5 seconds at cruise speed.
var WORLD_CYCLE = 220.0
var DEPOT_OFF = 40.0
var BRIDGE_OFF = 140.0
var NO_FEATURE = -999999

# RGB565 palette
var C_HUD_BG = 0x0863         # rgb(8, 12, 30)
var C_HUD_HI = 0x1928         # rgb(30, 36, 64)
var C_HUD_RED = 0xE1A5        # rgb(228, 52, 40)
var C_CLOCK = 0xFF4E          # rgb(255, 232, 112)
var C_CLOCK_DIM = 0x7BA7      # rgb(126, 116, 62)
var C_CLOCK_SHADOW = 0x59A1   # rgb(92, 54, 10)

var C_LAND_A = 0x1B05         # rgb(24, 96, 42)
var C_LAND_B = 0x1264         # rgb(18, 78, 34)
var C_BANK = 0xACCA           # rgb(172, 154, 80)
var C_WATER_A = 0x12B8        # rgb(20, 86, 196)
var C_WATER_B = 0x1255        # rgb(16, 72, 172)
var C_WATER_GLINT = 0x65BF    # rgb(96, 180, 248)
var C_WATER_DARK = 0x096E     # rgb(10, 44, 112)

var C_TREE_DARK = 0x09A3      # rgb(9, 54, 26)
var C_TREE_MID = 0x2385       # rgb(32, 112, 46)
var C_TREE_HI = 0x4CE8        # rgb(76, 156, 68)

var C_PLAYER_HI = 0xFFFF      # white nose tip
var C_PLAYER = 0xDF3E         # rgb(220, 228, 242)
var C_PLAYER_WING = 0xC69C    # rgb(198, 208, 228)
var C_PLAYER_TIP = 0xEA26     # rgb(236, 68, 48)
var C_CANOPY = 0x4DFF         # rgb(72, 190, 252)

var C_FLAME1 = 0xFC84         # rgb(255, 144, 32)
var C_FLAME2 = 0xFF4F         # rgb(255, 232, 120)
var C_BULLET = 0xFFB2         # rgb(255, 244, 150)

var C_ENEMY_BODY = 0xE1A5     # rgb(226, 52, 44)
var C_ENEMY_HI = 0xFC68       # rgb(252, 142, 64)
var C_ENEMY_DARK = 0x60A3     # rgb(98, 22, 24)
var C_ENEMY_HULL = 0xC965     # rgb(202, 46, 44)
var C_ENEMY_DECK = 0xF75B     # rgb(244, 234, 216)
var C_ENEMY_CABIN = 0x3A2B    # rgb(60, 70, 92)
var C_ROTOR = 0xD71E          # rgb(214, 226, 242)
var C_ROTOR_DIM = 0x8CD6      # rgb(138, 152, 176)

var C_DEPOT_DARK = 0x31A8     # rgb(52, 52, 64)
var C_DEPOT_WHITE = 0xF7BD    # rgb(246, 244, 232)
var C_DEPOT_RED = 0xE185      # rgb(224, 48, 40)
var C_DEPOT_GRAY = 0x8452     # rgb(128, 136, 150)

var C_BRIDGE = 0x9BA8         # rgb(156, 116, 68)
var C_BRIDGE_HI = 0xD5AE      # rgb(212, 180, 112)
var C_BRIDGE_DARK = 0x51E4    # rgb(86, 60, 34)
var C_BRIDGE_CHAR = 0x20C2    # rgb(34, 26, 22)
var C_BRIDGE_LIGHT = 0xEE91   # rgb(236, 210, 140)

var C_DASH_BG = 0x0863        # rgb(10, 12, 24)
var C_DASH_HI = 0x2968        # rgb(40, 44, 70)
var C_DASH_LABEL = 0xB54D     # rgb(176, 168, 108)
var C_FUEL_GREEN = 0x470D     # rgb(64, 224, 104)
var C_FUEL_YELLOW = 0xFEC8    # rgb(252, 216, 64)
var C_FUEL_RED = 0xF1C5       # rgb(240, 56, 40)
var C_FUEL_DIM = 0x2147       # rgb(36, 40, 58)
var C_FLASH = 0xFFFF

# Explosion/particle palettes
var BURST_FIRE = [0xFFFF, 0xFEEC, 0xFEEC, 0xFC04, 0xFC04, 0xE1A5, 0xE1A5, 0x80E3]
var BURST_WATER = [0xFFFF, 0xDF9F, 0x65BF, 0x65BF, 0xFEEC, 0xFC04, 0xE1A5]
var BURST_BRIDGE = [0xFFFF, 0xFEEC, 0xFC04, 0xFC04, 0x9BA8, 0x9BA8, 0xD5AE]
var BURST_FUEL = [0xFFFF, 0x470D, 0x470D, 0xFEEC, 0xDF9F]

# Deterministic tree scatter along each bank slot
var TREE_L_OFF = [3, 7, 5, 9, 2, 6, 4, 8, 5, 3]
var TREE_R_OFF = [6, 2, 8, 4, 7, 3, 9, 5, 4, 6]
var TREE_YOFF = [0, 5, 2, 8, 4, 1, 7, 3, 6, 2]
var TREE_KIND = [0, 1, 1, 2, 0, 1, 2, 0, 1, 2]

var last_ms = 0
var scroll = 0.0
var sim_speed = 22.0

var player_x = 32.0
var shot_timer = 0.25
var spawn_timer = 0.55
var muzzle_t = 0.0
var hurt_timer = 0.0
var refuel_flash = 0.0
var fuel = 60.0

var enemies = []       # [kind 0 heli / 1 boat / 2 jet, world_y, offset_x, phase, extra_vy]
var shots = []         # [x, y]
var particles = []     # [x, y, vx, vy, life, max_life, color]

var depot_k = NO_FEATURE
var depot_wy = 0.0
var depot_sy = 0.0
var depot_cx = 32.0
var last_depot_k = NO_FEATURE

var bridge_k = NO_FEATURE
var bridge_wy = 0.0
var bridge_sy = 0.0
var bridge_cx = 32.0
var bridge_hw = 12.0
var destroyed_bridge_k = NO_FEATURE

def absf(v)
  if v < 0.0
    return -v
  end
  return v
end

# Winding river centerline (x) and half-width for a world row.
def river_center(wy)
  return 32.0 + 8.5 * math.sin(wy * 0.043) + 3.5 * math.sin(wy * 0.101 + 1.2)
end

def river_half(wy)
  return 12.5 + 3.0 * math.sin(wy * 0.029 + 0.5) + 1.2 * math.sin(wy * 0.077 + 2.1)
end

# World y -> screen y (the world scrolls downward as scroll grows).
def screen_y(wy)
  return real(PLAY_BOT) + scroll - wy
end

def add_burst(x, y, count, mode)
  var cols = BURST_FIRE
  if mode == 1
    cols = BURST_WATER
  elif mode == 2
    cols = BURST_BRIDGE
  elif mode == 3
    cols = BURST_FUEL
  end
  var nc = size(cols)
  var i = 0
  while i < count
    var ang = TWO_PI * i / count + cw_random(45) / 100.0
    var sp = 14.0 + cw_random(34)
    var life = 0.25 + cw_random(36) / 100.0
    var col = cols[cw_random(nc)]
    particles.push([x, y, math.cos(ang) * sp, math.sin(ang) * sp, life, life, col])
    i = i + 1
  end
end

def spawn_enemy(kind)
  var wy = scroll + real(PLAY_H) + 2.0 + cw_random(7)
  var hw = river_half(wy)
  var lim = int(hw - 4.0)
  if lim < 1
    lim = 1
  end
  var ox = real(cw_random(lim * 2 + 1) - lim)
  var phase = cw_random(628) / 100.0
  var vy = 0.0
  if kind == 0
    vy = 3.0 + cw_random(30) / 10.0
  elif kind == 1
    vy = 0.6 + cw_random(10) / 10.0
  else
    vy = 7.0 + cw_random(35) / 10.0
  end
  enemies.push([kind, wy, ox, phase, vy])
end

def spawn_next_enemy()
  var r = cw_random(100)
  if r < 40
    spawn_enemy(0)
  elif r < 75
    spawn_enemy(1)
  else
    spawn_enemy(2)
  end
end

def enemy_x(e, now)
  var kind = e[0]
  var wy = e[1]
  var cx = river_center(wy)
  var hw = river_half(wy)
  var wob = 0.0
  if kind == 0 || kind == 2
    wob = math.sin(now * 0.0024 + e[3]) * 2.2
  else
    wob = math.sin(now * 0.0018 + e[3]) * 0.8
  end
  var x = cx + e[2] + wob
  var lim = hw - 3.5
  if lim < 1.0
    lim = 1.0
  end
  if x < cx - lim
    x = cx - lim
  elif x > cx + lim
    x = cx + lim
  end
  return x
end

def update_features()
  depot_k = NO_FEATURE
  bridge_k = NO_FEATURE
  var base = int(math.floor(scroll / WORLD_CYCLE))
  var k = base - 1
  while k <= base + 2
    var dwy = real(k) * WORLD_CYCLE + DEPOT_OFF
    var dsy = real(PLAY_BOT) + scroll - dwy
    if dsy > real(PLAY_TOP) - 10.0 && dsy < real(PLAY_BOT) + 12.0
      depot_k = k
      depot_wy = dwy
      depot_sy = dsy
      depot_cx = river_center(dwy)
    end
    var bwy = real(k) * WORLD_CYCLE + BRIDGE_OFF
    var bsy = real(PLAY_BOT) + scroll - bwy
    if bsy > real(PLAY_TOP) - 12.0 && bsy < real(PLAY_BOT) + 12.0
      bridge_k = k
      bridge_wy = bwy
      bridge_sy = bsy
      bridge_cx = river_center(bwy)
      bridge_hw = river_half(bwy)
    end
    k = k + 1
  end
end

# ---------------------------------------------------------------------------
# Drawing

def draw_terrain()
  var y = PLAY_TOP
  while y <= PLAY_BOT
    var wy = scroll + real(PLAY_BOT - y)
    var cx = river_center(wy)
    var hw = river_half(wy)
    var xl = int(math.floor(cx - hw))
    var xr = int(math.floor(cx + hw))
    if xl < 2
      xl = 2
    end
    if xr > 61
      xr = 61
    end

    var lb = int(math.floor(wy / 7.0)) % 2
    var lcol = C_LAND_A
    if lb == 1
      lcol = C_LAND_B
    end
    var wb = int(math.floor(wy / 4.0)) % 2
    var wcol = C_WATER_A
    if wb == 1
      wcol = C_WATER_B
    end

    cw_fill_rect(0, y, 64, 1, lcol)
    cw_fill_rect(xl - 1, y, 1, 1, C_BANK)
    cw_fill_rect(xr + 1, y, 1, 1, C_BANK)
    cw_fill_rect(xl, y, xr - xl + 1, 1, wcol)

    # Scrolling pale water glints, tied to world rows so they drift with river.
    var wi = int(math.floor(wy))
    if wi % 5 == 0
      var span = xr - xl - 6
      if span > 0
        var q = int(math.floor(wy / 5.0))
        var gx = xl + 3 + (q * 7 + 3) % span
        var gl = 2 + (q * 3) % 2
        if gx + gl - 1 > xr - 1
          gl = xr - gx
        end
        if gl > 0
          cw_fill_rect(gx, y, gl, 1, C_WATER_GLINT)
        end
      end
    end
    y = y + 1
  end
end

def draw_tree(x, y, kind)
  if kind == 0
    cw_fill_rect(x, y, 2, 2, C_TREE_DARK)
    cw_pixel(x, y, C_TREE_HI)
  elif kind == 1
    cw_fill_rect(x - 1, y - 1, 3, 3, C_TREE_DARK)
    cw_fill_rect(x, y - 1, 2, 2, C_TREE_MID)
    cw_pixel(x, y - 1, C_TREE_HI)
    cw_pixel(x + 1, y, C_TREE_MID)
  else
    cw_fill_rect(x - 1, y, 2, 2, C_TREE_DARK)
    cw_fill_rect(x + 1, y - 1, 2, 2, C_TREE_MID)
    cw_pixel(x + 1, y - 1, C_TREE_HI)
    cw_pixel(x - 1, y, C_TREE_MID)
  end
end

def draw_trees()
  var step = 10.5
  var n0 = int(math.floor(scroll / step)) - 1
  var n1 = int(math.floor((scroll + real(PLAY_H)) / step)) + 1
  var n = n0
  while n <= n1
    var idx = n % 10
    if idx < 0
      idx = idx + 10
    end
    var wy = real(n) * step + real(TREE_YOFF[idx])
    var syf = real(PLAY_BOT) + scroll - wy
    if syf >= real(PLAY_TOP) - 1.0 && syf <= real(PLAY_BOT) + 1.0
      var sy = int(math.floor(syf + 0.5))
      var cx = river_center(wy)
      var hw = river_half(wy)
      var xl = int(math.floor(cx - hw))
      var xr = int(math.floor(cx + hw))
      var lx = xl - 2 - TREE_L_OFF[idx]
      if lx >= 2 && lx + 1 <= xl - 2
        draw_tree(lx, sy, TREE_KIND[idx])
      end
      var rx = xr + 2 + TREE_R_OFF[idx]
      if rx <= 61 && rx - 1 >= xr + 2
        draw_tree(rx, sy, TREE_KIND[idx])
      end
    end
    n = n + 1
  end
end

def draw_depot(now)
  if depot_k <= -900000 || depot_k == last_depot_k
    return
  end
  var x = int(math.floor(depot_cx + 0.5))
  var y = int(math.floor(depot_sy + 0.5))
  if y < PLAY_TOP - 6 || y > PLAY_BOT + 6
    return
  end
  # Dark hull rim and wake dashes
  cw_fill_rect(x - 5, y - 3, 11, 7, C_DEPOT_DARK)
  cw_fill_rect(x - 4, y - 2, 9, 5, C_DEPOT_WHITE)
  # Red/white striped fuel tank
  cw_fill_rect(x - 4, y - 2, 2, 5, C_DEPOT_RED)
  cw_fill_rect(x, y - 2, 2, 5, C_DEPOT_RED)
  cw_fill_rect(x + 4, y - 2, 1, 5, C_DEPOT_RED)
  # Gray valve cap and tiny blinking beacons
  cw_pixel(x - 5, y - 1, C_DEPOT_GRAY)
  cw_pixel(x - 5, y, C_DEPOT_GRAY)
  cw_pixel(x + 5, y - 1, C_DEPOT_GRAY)
  cw_pixel(x + 5, y, C_DEPOT_GRAY)
  cw_pixel(x, y - 3, C_DEPOT_GRAY)
  if int(now / 250) % 2 == 0
    cw_pixel(x - 4, y - 3, C_CLOCK)
    cw_pixel(x + 4, y - 3, C_CLOCK)
  end
  if int(now / 130) % 2 == 0
    cw_pixel(x - 4, y + 4, C_WATER_GLINT)
  else
    cw_pixel(x + 4, y + 4, C_WATER_GLINT)
  end
end

def draw_heli(x, y, now, phase)
  var spin = int(now / 70.0 + phase * 5.0) % 2
  # Main rotor spins behind the fuselage.
  if spin == 0
    cw_fill_rect(x - 4, y - 1, 9, 1, C_ROTOR)
  else
    cw_fill_rect(x, y - 4, 1, 7, C_ROTOR_DIM)
    cw_pixel(x, y - 4, C_ROTOR)
    cw_pixel(x, y + 2, C_ROTOR)
  end
  # Tail boom and small tail rotor
  cw_fill_rect(x, y + 2, 1, 4, C_ENEMY_DARK)
  if spin == 0
    cw_pixel(x, y + 5, C_ROTOR_DIM)
  else
    cw_fill_rect(x - 1, y + 5, 3, 1, C_ROTOR_DIM)
  end
  # Compact red fuselage with lit canopy
  cw_fill_rect(x - 1, y - 2, 3, 4, C_ENEMY_BODY)
  cw_pixel(x - 1, y - 2, C_ENEMY_HI)
  cw_pixel(x, y - 1, C_ENEMY_DECK)
  cw_pixel(x + 1, y + 1, C_ENEMY_DARK)
end

def draw_boat(x, y, now)
  # Slender pointed hull: red sides, bright bow, cream centerline deck.
  cw_fill_rect(x - 1, y - 5, 3, 1, C_ENEMY_HULL)
  cw_fill_rect(x - 2, y - 4, 5, 1, C_ENEMY_HI)
  cw_fill_rect(x - 3, y - 3, 7, 6, C_ENEMY_HULL)
  cw_fill_rect(x - 2, y + 3, 5, 1, C_ENEMY_DARK)
  cw_fill_rect(x - 1, y + 4, 3, 1, C_ENEMY_DARK)
  # Narrow deck leaves two pixels of red hull showing on each side.
  cw_fill_rect(x - 1, y - 4, 3, 1, C_ENEMY_DECK)
  cw_fill_rect(x - 1, y - 3, 3, 5, C_ENEMY_DECK)
  cw_pixel(x - 1, y - 2, C_PLAYER_WING)
  cw_pixel(x + 1, y - 2, C_PLAYER_WING)
  # Dark wheelhouse with a lit window.
  cw_fill_rect(x - 1, y - 1, 3, 2, C_ENEMY_CABIN)
  cw_pixel(x, y - 1, C_ENEMY_HI)
  # Animated white wake trailing from the stern.
  if int(now / 120.0) % 2 == 0
    cw_pixel(x - 2, y + 5, C_WATER_GLINT)
    cw_pixel(x + 2, y + 5, C_WATER_GLINT)
  else
    cw_pixel(x - 3, y + 4, C_WATER_GLINT)
    cw_pixel(x + 3, y + 4, C_WATER_GLINT)
  end
end

def draw_enemy_jet(x, y, now)
  # Red jet pointing down at the player, exhaust flickering above its tail.
  if int(now / 55.0) % 2 == 0
    cw_fill_rect(x, y - 5, 1, 2, C_FLAME1)
    cw_pixel(x, y - 5, C_FLAME2)
  else
    cw_pixel(x, y - 5, C_FLAME2)
    cw_pixel(x, y - 4, C_FLAME1)
  end
  cw_fill_rect(x - 1, y - 3, 3, 5, C_ENEMY_BODY)
  cw_fill_rect(x - 4, y - 1, 9, 2, C_ENEMY_DARK)
  cw_fill_rect(x - 2, y + 1, 5, 1, C_ENEMY_DARK)
  cw_pixel(x - 4, y - 1, C_ENEMY_HI)
  cw_pixel(x + 4, y - 1, C_ENEMY_HI)
  cw_pixel(x - 4, y, C_ENEMY_HI)
  cw_pixel(x + 4, y, C_ENEMY_HI)
  cw_fill_rect(x - 1, y - 2, 3, 4, C_ENEMY_BODY)
  cw_pixel(x, y - 2, C_ENEMY_HI)
  cw_fill_rect(x - 1, y, 3, 1, C_CANOPY)
  cw_fill_rect(x - 1, y + 2, 3, 1, C_ENEMY_HI)
  cw_pixel(x, y + 3, C_FLAME2)
end

def draw_enemies(now)
  var i = 0
  while i < size(enemies)
    var e = enemies[i]
    var ex = int(math.floor(enemy_x(e, now) + 0.5))
    var ey = int(math.floor(screen_y(e[1]) + 0.5))
    if ey > PLAY_TOP - 8 && ey < PLAY_BOT + 8
      if e[0] == 0
        draw_heli(ex, ey, now, e[3])
      elif e[0] == 1
        draw_boat(ex, ey, now)
      else
        draw_enemy_jet(ex, ey, now)
      end
    end
    i = i + 1
  end
end

def draw_player(now)
  if hurt_timer > 0.0 && int(now / 60.0) % 2 == 0
    return
  end
  var cx = int(math.floor(player_x + 0.5))
  var cy = int(math.floor(PLAYER_Y + 0.5))

  # Swept wings with red tips
  cw_fill_rect(cx - 4, cy - 2, 9, 2, C_PLAYER_WING)
  cw_fill_rect(cx - 3, cy, 7, 1, C_PLAYER_WING)
  cw_fill_rect(cx - 2, cy + 1, 5, 1, C_PLAYER_WING)
  cw_fill_rect(cx - 4, cy - 2, 1, 2, C_PLAYER_TIP)
  cw_fill_rect(cx + 4, cy - 2, 1, 2, C_PLAYER_TIP)

  # Fuselage and nose
  cw_fill_rect(cx, cy - 5, 1, 1, C_PLAYER_HI)
  cw_fill_rect(cx - 1, cy - 4, 3, 5, C_PLAYER)
  cw_fill_rect(cx, cy - 4, 1, 2, C_PLAYER_HI)

  # Blue canopy
  cw_fill_rect(cx - 1, cy - 2, 3, 2, C_CANOPY)
  cw_pixel(cx - 1, cy - 2, C_PLAYER_HI)

  # Twin tail fins
  cw_fill_rect(cx - 2, cy + 2, 1, 2, C_PLAYER_WING)
  cw_fill_rect(cx + 2, cy + 2, 1, 2, C_PLAYER_WING)
  cw_pixel(cx, cy + 2, C_ENEMY_CABIN)

  # Flickering afterburner
  if int(now / 55.0) % 2 == 0
    cw_fill_rect(cx - 1, cy + 3, 3, 1, C_FLAME1)
    cw_fill_rect(cx, cy + 4, 1, 1, C_FLAME2)
  else
    cw_fill_rect(cx, cy + 3, 1, 2, C_FLAME1)
    cw_pixel(cx, cy + 4, C_FLAME2)
  end

  if muzzle_t > 0.0
    cw_pixel(cx, cy - 6, C_FLASH)
    cw_pixel(cx - 1, cy - 5, C_FLAME2)
    cw_pixel(cx + 1, cy - 5, C_FLAME2)
  end
end

def draw_shots()
  var i = 0
  while i < size(shots)
    var s = shots[i]
    var x = int(math.floor(s[0] + 0.5))
    var y = int(math.floor(s[1] + 0.5))
    cw_fill_rect(x, y, 1, 3, C_BULLET)
    cw_pixel(x, y, C_FLASH)
    i = i + 1
  end
end

def draw_deck(x0, x1, by)
  if x1 < x0
    return
  end
  var w = x1 - x0 + 1
  cw_fill_rect(x0, by - 2, w, 1, C_BRIDGE_LIGHT)
  cw_fill_rect(x0, by - 1, w, 2, C_BRIDGE)
  cw_fill_rect(x0, by + 1, w, 1, C_BRIDGE_DARK)
  var x = x0 + 2
  while x < x1
    cw_pixel(x, by - 1, C_BRIDGE_HI)
    cw_pixel(x, by, C_BRIDGE_DARK)
    x = x + 5
  end
end

def draw_bridge(now)
  if bridge_k <= -900000
    return
  end
  var by = int(math.floor(bridge_sy + 0.5))
  if by < PLAY_TOP - 4 || by > PLAY_BOT + 5
    return
  end
  var x0 = int(math.floor(bridge_cx - bridge_hw + 0.5)) - 7
  var x1 = int(math.floor(bridge_cx + bridge_hw + 0.5)) + 7
  if x0 < 0
    x0 = 0
  end
  if x1 > 63
    x1 = 63
  end
  var gx = int(math.floor(bridge_cx + 0.5))

  if bridge_k == destroyed_bridge_k
    var gl = gx - 8
    var gr = gx + 8
    if gl > x0
      draw_deck(x0, gl - 1, by)
      cw_fill_rect(gl - 2, by - 2, 2, 4, C_BRIDGE_CHAR)
      cw_pixel(gl - 3, by - 1, C_BRIDGE_CHAR)
      cw_pixel(gl - 2, by + 2, C_BRIDGE_CHAR)
    end
    if gr < x1
      draw_deck(gr + 1, x1, by)
      cw_fill_rect(gr, by - 2, 2, 4, C_BRIDGE_CHAR)
      cw_pixel(gr + 2, by, C_BRIDGE_CHAR)
      cw_pixel(gr + 1, by + 2, C_BRIDGE_CHAR)
    end
    # Glowing embers on the broken ends
    if int(now / 170.0) % 2 == 0
      cw_pixel(gl - 1, by - 1, C_FLAME2)
      cw_pixel(gr, by, C_FLAME1)
    else
      cw_pixel(gl - 2, by, C_FLAME1)
      cw_pixel(gr + 1, by - 1, C_FLAME2)
    end
  else
    draw_deck(x0, x1, by)
    # End posts
    cw_fill_rect(x0, by - 3, 1, 5, C_BRIDGE_HI)
    cw_fill_rect(x1, by - 3, 1, 5, C_BRIDGE_HI)
    cw_pixel(x0, by - 3, C_CLOCK)
    cw_pixel(x1, by - 3, C_CLOCK)
  end
end

def draw_particles()
  var i = 0
  while i < size(particles)
    var p = particles[i]
    cw_pixel(p[0], p[1], p[6])
    i = i + 1
  end
end

# Bold 5x7 arcade score digits (2px vertical stems, solid bars).
var RR_DIGITS = [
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

def draw_rr_digit(x, y, d, col, shadow)
  var rows = RR_DIGITS[d]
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

def draw_rr_label_char(x, y, rows, col)
  var r = 0
  while r < 5
    var bits = rows[r]
    var c = 0
    while c < 3
      if ((bits >> (2 - c)) & 1) != 0
        cw_pixel(x + c, y + r, col)
      end
      c = c + 1
    end
    r = r + 1
  end
end

def draw_rr_plane(x, y)
  cw_pixel(x + 3, y, C_PLAYER_TIP)
  cw_fill_rect(x + 1, y + 1, 5, 1, C_PLAYER)
  cw_fill_rect(x, y + 2, 3, 1, C_PLAYER)
  cw_pixel(x + 3, y + 2, C_CANOPY)
  cw_fill_rect(x + 4, y + 2, 3, 1, C_PLAYER)
  cw_fill_rect(x + 1, y + 3, 5, 1, C_PLAYER_WING)
  cw_pixel(x + 2, y + 4, C_PLAYER)
  cw_pixel(x + 4, y + 4, C_PLAYER)
end

def draw_hud(now)
  var hh = cw_hour()
  var mm = cw_minute()
  var ss = cw_second()

  cw_fill_rect(0, 0, 64, HUD_H, C_HUD_BG)
  cw_fill_rect(0, 1, 64, 1, C_HUD_HI)
  cw_fill_rect(0, HUD_H - 2, 64, 1, C_HUD_RED)
  cw_fill_rect(0, HUD_H - 1, 64, 1, C_DASH_BG)
  cw_pixel(1, 0, C_CLOCK)
  cw_pixel(62, 0, C_CLOCK)
  cw_pixel(1, HUD_H - 3, C_CLOCK_DIM)
  cw_pixel(62, HUD_H - 3, C_CLOCK_DIM)

  var label_col = C_WATER_GLINT
  draw_rr_label_char(2, 2, [7, 2, 2, 2, 2], label_col)   # T
  draw_rr_label_char(6, 2, [7, 2, 2, 2, 7], label_col)   # I
  draw_rr_label_char(10, 2, [5, 7, 7, 5, 5], label_col)  # M
  draw_rr_label_char(14, 2, [7, 4, 6, 4, 7], label_col)  # E

  draw_rr_digit(19, 1, int(hh / 10), C_CLOCK, C_CLOCK_SHADOW)
  draw_rr_digit(25, 1, hh % 10, C_CLOCK, C_CLOCK_SHADOW)
  var cc = C_CLOCK_DIM
  if ss % 2 == 0
    cc = C_CLOCK
  end
  cw_fill_rect(31, 2, 2, 2, cc)
  cw_fill_rect(31, 5, 2, 2, cc)
  draw_rr_digit(34, 1, int(mm / 10), C_CLOCK, C_CLOCK_SHADOW)
  draw_rr_digit(40, 1, mm % 10, C_CLOCK, C_CLOCK_SHADOW)

  draw_rr_plane(54, 2)
end

def draw_dashboard(now)
  cw_fill_rect(0, DASH_TOP, 64, 64 - DASH_TOP, C_DASH_BG)
  cw_fill_rect(0, DASH_TOP, 64, 1, C_DASH_HI)
  cw_fill_rect(0, DASH_TOP + 1, 64, 1, 0x0000)

  cw_text(3, 56, "FUEL", C_DASH_LABEL, 1)

  var frac = fuel / 100.0
  if frac < 0.0
    frac = 0.0
  elif frac > 1.0
    frac = 1.0
  end
  var lit = int(frac * 10.0 + 0.5)
  var gcol = C_FUEL_GREEN
  if fuel <= 30.0
    gcol = C_FUEL_RED
  elif fuel <= 60.0
    gcol = C_FUEL_YELLOW
  end
  if refuel_flash > 0.0 && int(now / 55.0) % 2 == 0
    gcol = C_FLASH
  end

  var i = 0
  while i < 10
    var bx = 30 + i * 3
    var col = C_FUEL_DIM
    if i < lit
      col = gcol
      if fuel < 15.0 && int(now / 220.0) % 2 == 0
        col = C_FUEL_DIM
      end
    end
    cw_fill_rect(bx, 58, 2, 3, col)
    i = i + 1
  end
  cw_pixel(60, 57, C_DASH_HI)
  cw_pixel(60, 61, C_DASH_HI)
end

# ---------------------------------------------------------------------------
# Simulation

def setup()
  last_ms = cw_millis()
  scroll = 0.0
  player_x = river_center(real(PLAY_BOT) - PLAYER_Y)
  shot_timer = 0.16
  spawn_timer = 0.55
  muzzle_t = 0.0
  hurt_timer = 0.0
  refuel_flash = 0.0
  fuel = 60.0
  enemies = []
  shots = []
  particles = []
  depot_k = NO_FEATURE
  bridge_k = NO_FEATURE
  last_depot_k = NO_FEATURE
  destroyed_bridge_k = NO_FEATURE

  # Start with immediate action in the river: a heli ahead and a boat near
  # the top, both already visible on the playfield.
  spawn_enemy(0)
  spawn_enemy(1)
  enemies[0][1] = scroll + 25.0
  enemies[1][1] = scroll + 38.0
  cw_clear(C_WATER_B)
end

def update()
  var now = cw_millis()
  var dt = now - last_ms
  if dt > 250 || dt < 0
    dt = 33
  end
  last_ms = now
  var dts = dt / 1000.0
  var t_sec = now / 1000.0

  # Cruise speed with a subtle surge so the river breathes.
  sim_speed = 22.0 + 1.5 * math.sin(t_sec * 0.5)
  scroll = scroll + sim_speed * dts

  # Timers
  if shot_timer > 0.0
    shot_timer = shot_timer - dts
  end
  if muzzle_t > 0.0
    muzzle_t = muzzle_t - dts
    if muzzle_t < 0.0
      muzzle_t = 0.0
    end
  end
  if hurt_timer > 0.0
    hurt_timer = hurt_timer - dts
    if hurt_timer < 0.0
      hurt_timer = 0.0
    end
  end
  if refuel_flash > 0.0
    refuel_flash = refuel_flash - dts
    if refuel_flash < 0.0
      refuel_flash = 0.0
    end
  end

  # Fuel burns slowly; fuel depots top it back off when overflown.
  fuel = fuel - 4.0 * dts
  if fuel < 5.0
    fuel = 5.0
  end

  # Move enemies, remove them off-screen, and check ramming the player.
  var i = 0
  while i < size(enemies)
    var e = enemies[i]
    e[1] = e[1] - e[4] * dts
    var ey = screen_y(e[1])
    if ey > real(PLAY_BOT) + 12.0 || ey < real(PLAY_TOP) - 20.0
      enemies.remove(i)
    else
      var ex = enemy_x(e, now)
      var dx = ex - player_x
      var dy = ey - PLAYER_Y
      if dx * dx + dy * dy < 24.0 && hurt_timer <= 0.0 && ey > real(PLAY_TOP)
        var kind = e[0]
        enemies.remove(i)
        add_burst(ex, ey, 12, 0)
        if kind == 1
          add_burst(ex, ey, 6, 1)
        end
        hurt_timer = 0.55
      else
        i = i + 1
      end
    end
  end

  # Auto-pilot: follow the river, steering toward the nearest enemy ahead.
  var pwy = scroll + (real(PLAY_BOT) - PLAYER_Y)
  var pcx = river_center(pwy)
  var phw = river_half(pwy)
  var target_x = pcx + 1.2 * math.sin(now * 0.0013)
  var best = 9999.0
  var j = 0
  while j < size(enemies)
    var e = enemies[j]
    var ey = screen_y(e[1])
    if ey > real(PLAY_TOP) + 3.0 && ey < PLAYER_Y - 6.0
      var ex = enemy_x(e, now)
      var dist_y = PLAYER_Y - ey
      if dist_y < 34.0
        var score = dist_y + absf(ex - player_x) * 0.55
        if score < best
          best = score
          target_x = ex
        end
      end
    end
    j = j + 1
  end
  var lim = phw - 4.0
  if lim < 1.0
    lim = 1.0
  end
  if target_x < pcx - lim
    target_x = pcx - lim
  elif target_x > pcx + lim
    target_x = pcx + lim
  end
  var follow = dts * 5.5
  if follow > 1.0
    follow = 1.0
  end
  player_x = player_x + (target_x - player_x) * follow
  if player_x < pcx - lim
    player_x = pcx - lim
  elif player_x > pcx + lim
    player_x = pcx + lim
  end

  # Continuous arcade fire; shots travel straight up.
  if shot_timer <= 0.0
    shots.push([player_x, PLAYER_Y - 5.0])
    shot_timer = 0.24 + cw_random(8) / 100.0
    muzzle_t = 0.07
  end

  i = 0
  while i < size(shots)
    var s = shots[i]
    s[1] = s[1] - 145.0 * dts
    if s[1] < real(PLAY_TOP) - 2.0
      shots.remove(i)
    else
      var hit = -1
      var k = 0
      while k < size(enemies)
        var e = enemies[k]
        var ex = enemy_x(e, now)
        var ey = screen_y(e[1])
        var dx = s[0] - ex
        var dy = s[1] - ey
        var rr = 5.0
        if e[0] == 1
          rr = 5.8
        end
        if dx * dx + dy * dy <= rr * rr
          hit = k
          break
        end
        k = k + 1
      end
      if hit >= 0
        var e = enemies[hit]
        var ex = enemy_x(e, now)
        var ey = screen_y(e[1])
        var kind = e[0]
        enemies.remove(hit)
        if kind == 1
          add_burst(ex, ey, 15, 1)
        else
          add_burst(ex, ey, 13, 0)
        end
        shots.remove(i)
      else
        i = i + 1
      end
    end
  end

  # Update particles.
  i = 0
  while i < size(particles)
    var p = particles[i]
    p[0] = p[0] + p[2] * dts
    p[1] = p[1] + p[3] * dts
    p[4] = p[4] - dts
    if p[4] <= 0.0
      particles.remove(i)
    else
      i = i + 1
    end
  end

  # Resolve visible depot/bridge, then trigger pickups and demolition.
  update_features()

  if depot_k > -900000
    if depot_k != last_depot_k && depot_sy >= PLAYER_Y - 10.0 && depot_sy <= PLAYER_Y + 20.0
      last_depot_k = depot_k
      fuel = 100.0
      refuel_flash = 0.55
      add_burst(depot_cx, PLAYER_Y - 7.0, 12, 3)
    end
  end

  if bridge_k > -900000
    if bridge_k != destroyed_bridge_k && bridge_sy >= 33.0
      destroyed_bridge_k = bridge_k
      add_burst(bridge_cx, bridge_sy, 18, 2)
      add_burst(bridge_cx - 5.0, bridge_sy, 5, 2)
      add_burst(bridge_cx + 5.0, bridge_sy, 5, 2)
    end
  end

  # Spawn the next enemy wave.
  if spawn_timer > 0.0
    spawn_timer = spawn_timer - dts
  end
  if spawn_timer <= 0.0
    if size(enemies) < 4
      spawn_next_enemy()
    end
    spawn_timer = 0.78 + cw_random(65) / 100.0
  end

  # Render
  cw_clear(C_WATER_B)
  draw_terrain()
  draw_trees()
  draw_depot(now)
  draw_enemies(now)
  draw_player(now)
  draw_shots()
  draw_bridge(now)
  draw_particles()
  draw_hud(now)
  draw_dashboard(now)
end
