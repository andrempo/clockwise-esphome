# Alien March clockface in Berry.
#
# Classic arcade scene on the 64x64 HUB75 matrix: a 5x3 formation of squid,
# crab and octopus aliens marches side to side and descends, a green laser
# cannon auto-aims and fires white shots, three green bunkers erode and blink
# when hit, orange bombs fall, and a red UFO crosses the top for bonus points.
# Clearing the formation starts a faster wave; being overrun flashes
# GAME OVER and restarts. The clock lives in the top score strip as a small
# size-1 HH:MM readout with a blinking colon, next to the 4-digit score.
# Playfield is y=9..53; y=54..63 stays clear for the notification overlay.

import math
import string

# --- RGB565 palette ---------------------------------------------------------
var C_BLACK = 0x0000
var C_SCORE = 0x07E0         # bright green score digits
var C_LINE = 0x01E0          # dim green HUD/ground separator
var C_TIME = 0xFFE0          # yellow HH:MM
var C_COLON = 0xFFFF         # bright colon (on)
var C_COLON_DIM = 0x6A21     # dim amber colon (off)
var C_GREEN = 0x07E0         # player + shields
var C_CYAN = 0x07FF          # squid aliens
var C_YELLOW = 0xFFE0        # crab aliens
var C_MAGENTA = 0xF81F       # octopus aliens
var C_RED = 0xF800           # UFO saucer / GAME OVER flash
var C_WHITE = 0xFFFF         # shots, explosions, flashes
var C_BOMB = 0xFC00          # orange alien bombs
var EXP_COLORS = [0xFFFF, 0xFFE0, 0xFC00]

# --- Layout / game constants ------------------------------------------------
var COLS = 5
var ROWS = 3
var STEP_W = 10              # column pitch (8 px sprite + 2 px gap)
var ROW_H = 8                # row pitch (6 px sprite + 2 px gap)
var FX_MIN = 1
var FX_MAX = 16              # 64 - (4*10 + 8)
var SHIELD_Y = 40
var SAUCER_Y = 9
var PLAYER_Y = 49
var SHIELD_X = [13, 28, 43]
var SHIELD_INIT = [0x7E, 0xFF, 0xFF, 0xE7, 0xC3]
var ROW_SCORES = [30, 20, 10]
var ALIEN_COLORS = [C_CYAN, C_YELLOW, C_MAGENTA]
var SAUCER_SCORES = [100, 200, 300]
var ERODE_OFF = [0, 0, -1, 0, 1, 0, 0, -1, 0, 1]

# --- Sprite bitmaps (8x6 aliens, 9x4 cannon, 11x5 saucer) -------------------
var SQUID_F0 = [
  "...11...",
  "..1111..",
  ".111111.",
  "11.11.11",
  ".111111.",
  "1.1..1.1"
]
var SQUID_F1 = [
  "...11...",
  "..1111..",
  ".111111.",
  "11.11.11",
  ".111111.",
  ".1.11.1."
]
var CRAB_F0 = [
  "1......1",
  ".111111.",
  "11.11.11",
  "11111111",
  ".1.11.1.",
  "1.1..1.1"
]
var CRAB_F1 = [
  ".1....1.",
  "..1111..",
  "11.11.11",
  "11111111",
  "1.1..1.1",
  ".1.11.1."
]
var OCTOPUS_F0 = [
  "..1111..",
  ".111111.",
  "11.11.11",
  "11111111",
  "1.1111.1",
  "1.1..1.1"
]
var OCTOPUS_F1 = [
  "..1111..",
  ".111111.",
  "11.11.11",
  "11111111",
  ".111111.",
  ".1.11.1."
]
var SPRITE_ROWS = [
  [SQUID_F0, SQUID_F1],
  [CRAB_F0, CRAB_F1],
  [OCTOPUS_F0, OCTOPUS_F1]
]
var PLAYER_ROWS = [
  "....1....",
  "..11111..",
  ".1111111.",
  "111111111"
]
var SAUCER_ROWS = [
  "...11111...",
  "..1111111..",
  "11111111111",
  "11111111111",
  ".11.111.11."
]

# --- Runtime state (fresh VM per activation, reset in setup()) --------------
var sprites = []
var player_runs = []
var saucer_runs = []
var shield_masks = []
var shield_runs = []
var shield_flash = [0, 0, 0]
var aliens = []
var bullets = []
var bombs = []
var particles = []

var score = 0
var wave = 1
var game_mode = 0           # 0 playing, 1 wave clear, 2 game over
var mode_timer = 0
var alive_count = 15
var fx = 8
var fy = 16
var fdir = 1
var anim = 0
var step_timer = 360
var bomb_timer = 900
var shoot_cd = 450
var px = 27.0
var aim_mode = 0            # 0 alien column, 1 saucer
var aim_col = 0
var player_invuln = 0
var saucer_active = false
var saucer_x = -11.0
var saucer_dir = 1
var saucer_timer = 4200
var popup_val = 0
var popup_x = 0
var popup_ms = 0
var last_ms = 0

# --- Sprite helpers ---------------------------------------------------------
def build_runs(rows)
  var runs = []
  var y = 0
  while y < size(rows)
    var row = rows[y]
    var x = 0
    while x < size(row)
      if row[x] == "1"
        var x0 = x
        while x < size(row) && row[x] == "1"
          x = x + 1
        end
        runs.push(x0)
        runs.push(y)
        runs.push(x - x0)
        runs.push(1)
      else
        x = x + 1
      end
    end
    y = y + 1
  end
  return runs
end

def build_sprites()
  sprites = []
  var k = 0
  while k < 3
    var frames = []
    var f = 0
    while f < 2
      frames.push(build_runs(SPRITE_ROWS[k][f]))
      f = f + 1
    end
    sprites.push(frames)
    k = k + 1
  end
  player_runs = build_runs(PLAYER_ROWS)
  saucer_runs = build_runs(SAUCER_ROWS)
end

# --- Shields ----------------------------------------------------------------
def rebuild_shield(si)
  var runs = []
  var ry = 0
  while ry < 5
    var m = shield_masks[si][ry]
    var x = 0
    while x < 8
      if (m & (1 << x)) != 0
        var x0 = x
        while x < 8 && (m & (1 << x)) != 0
          x = x + 1
        end
        runs.push([x0, ry, x - x0, 1])
      else
        x = x + 1
      end
    end
    ry = ry + 1
  end
  shield_runs[si] = runs
end

def reset_shields()
  shield_masks = []
  var si = 0
  while si < 3
    var rows = []
    var r = 0
    while r < 5
      rows.push(SHIELD_INIT[r])
      r = r + 1
    end
    shield_masks.push(rows)
    si = si + 1
  end
  shield_runs = [[], [], []]
  shield_flash = [0, 0, 0]
  si = 0
  while si < 3
    rebuild_shield(si)
    si = si + 1
  end
end

def shield_bunker_at(x)
  var i = 0
  while i < 3
    if x >= SHIELD_X[i] && x < SHIELD_X[i] + 8
      return i
    end
    i = i + 1
  end
  return -1
end

def shield_cell_alive(si, lx, ry)
  if lx < 0 || lx >= 8 || ry < 0 || ry >= 5
    return false
  end
  var m = shield_masks[si][ry]
  return ((m >> lx) & 1) != 0
end

def erode_shield(si, lx, ry)
  var k = 0
  while k < 10
    var x = lx + ERODE_OFF[k]
    var y = ry + ERODE_OFF[k + 1]
    if x >= 0 && x < 8 && y >= 0 && y < 5
      var bit = 1 << x
      var m = shield_masks[si][y]
      if (m & bit) != 0
        shield_masks[si][y] = m - bit
      end
    end
    k = k + 2
  end
  shield_flash[si] = 150
  rebuild_shield(si)
end

# --- Entities ---------------------------------------------------------------
def add_explosion(cx, cy, count)
  if size(particles) >= 36
    return
  end
  var i = 0
  while i < count
    if size(particles) >= 40
      return
    end
    var ang = cw_random(628) / 100.0
    var sp = 16.0 + cw_random(34)
    var life = 0.28 + cw_random(35) / 100.0
    particles.push([cx, cy, math.cos(ang) * sp, math.sin(ang) * sp, life, life])
    i = i + 1
  end
end

def update_particles(dts)
  var i = 0
  while i < size(particles)
    var p = particles[i]
    p[0] = p[0] + p[2] * dts
    p[1] = p[1] + p[3] * dts
    p[4] = p[4] - dts
    if p[4] <= 0.0 || p[0] < 0 || p[0] > 63 || p[1] < 9 || p[1] > 53
      particles.remove(i)
    else
      i = i + 1
    end
  end
end

def column_has_alive(c)
  var r = 0
  while r < ROWS
    if aliens[r][c] != 0
      return true
    end
    r = r + 1
  end
  return false
end

def pick_target()
  if saucer_active && cw_random(100) < 45
    aim_mode = 1
    return
  end
  var cols = []
  var c = 0
  while c < COLS
    if column_has_alive(c)
      cols.push(c)
    end
    c = c + 1
  end
  aim_mode = 0
  if size(cols) > 0
    aim_col = cols[cw_random(size(cols))]
  end
end

def spawn_bomb()
  var cols = []
  var c = 0
  while c < COLS
    if column_has_alive(c)
      cols.push(c)
    end
    c = c + 1
  end
  if size(cols) == 0
    return
  end
  var col = cols[cw_random(size(cols))]
  var r = ROWS - 1
  while r >= 0
    if aliens[r][col] != 0
      var bx = fx + col * STEP_W + 3 + cw_random(2)
      var by = fy + r * ROW_H + 6
      bombs.push([bx, by])
      return
    end
    r = r - 1
  end
end

def alien_interval()
  var base = 360 - (wave - 1) * 45
  if base < 190
    base = 190
  end
  var iv = base - (ROWS * COLS - alive_count) * 10
  if iv < 140
    iv = 140
  end
  return iv
end

def is_overrun()
  var r = ROWS - 1
  while r >= 0
    var c = 0
    while c < COLS
      if aliens[r][c] != 0
        if fy + r * ROW_H + 5 >= PLAYER_Y
          return true
        end
        return false
      end
      c = c + 1
    end
    r = r - 1
  end
  return false
end

def spawn_wave()
  aliens = []
  var r = 0
  while r < ROWS
    var row = []
    var c = 0
    while c < COLS
      row.push(1)
      c = c + 1
    end
    aliens.push(row)
    r = r + 1
  end
  alive_count = ROWS * COLS
  fx = 8
  fy = 16
  fdir = 1
  anim = 0
  step_timer = 360
  bomb_timer = 900
  shoot_cd = 450
  px = 27.0
  player_invuln = 0
  popup_ms = 0
  bullets = []
  bombs = []
  particles = []
  reset_shields()
  saucer_active = false
  saucer_x = -11.0
  saucer_dir = 1
  if wave == 1
    saucer_timer = 4200
  else
    saucer_timer = 5000 + cw_random(5000)
  end
  pick_target()
end

def trigger_game_over()
  game_mode = 2
  mode_timer = 2600
  bullets = []
  bombs = []
  saucer_active = false
  saucer_timer = 0
  add_explosion(px + 4.0, 51.0, 16)
end

# --- Gameplay update --------------------------------------------------------
def update_bullets(dts)
  var i = 0
  while i < size(bullets)
    var b = bullets[i]
    var bx = b[0]
    b[1] = b[1] - 66.0 * dts
    var top = int(b[1])
    var kill = false

    # UFO saucer (flies in the y=9..13 lane).
    if saucer_active
      var sx = int(saucer_x)
      if bx >= sx && bx <= sx + 10 && top <= SAUCER_Y + 4 && top + 2 >= SAUCER_Y
        saucer_active = false
        saucer_timer = 7000 + cw_random(6000)
        var bonus = SAUCER_SCORES[cw_random(3)]
        score = score + bonus
        add_explosion(sx + 5, SAUCER_Y + 2, 10)
        popup_val = bonus
        popup_x = sx - 3
        if popup_x < 1
          popup_x = 1
        end
        if popup_x > 47
          popup_x = 47
        end
        popup_ms = 700
        kill = true
      end
    end

    # Keep the top HUD strip (y=1..7) and separator (y=8) clean.
    if !kill && top < 9
      kill = true
    end

    # Aliens, lowest row first.
    if !kill
      var r = ROWS - 1
      while r >= 0 && !kill
        var ay = fy + r * ROW_H
        if top <= ay + 5 && top + 2 >= ay
          var c = 0
          while c < COLS && !kill
            if aliens[r][c] != 0
              var ax = fx + c * STEP_W
              if bx >= ax && bx <= ax + 7
                aliens[r][c] = 0
                alive_count = alive_count - 1
                score = score + ROW_SCORES[r]
                add_explosion(ax + 4, ay + 3, 8)
                kill = true
              end
            end
            c = c + 1
          end
        end
        r = r - 1
      end
    end

    # Shields: bullet climbs from below, so test bottom rows first.
    if !kill && top <= SHIELD_Y + 4 && top + 2 >= SHIELD_Y
      var si = shield_bunker_at(bx)
      if si >= 0
        var lx = bx - SHIELD_X[si]
        var ry = 4
        while ry >= 0 && !kill
          var py = SHIELD_Y + ry
          if py >= top && py <= top + 2
            if shield_cell_alive(si, lx, ry)
              erode_shield(si, lx, ry)
              kill = true
            end
          end
          ry = ry - 1
        end
      end
    end

    if kill
      bullets.remove(i)
    else
      i = i + 1
    end
  end
end

def update_bombs(dts)
  var i = 0
  while i < size(bombs)
    var b = bombs[i]
    var bx = b[0]
    b[1] = b[1] + 34.0 * dts
    var top = int(b[1])
    var kill = false

    if top >= 52
      add_explosion(bx, 52, 2)
      kill = true
    end

    # Shields: bomb falls from above, so test top rows first.
    if !kill && top <= SHIELD_Y + 4 && top + 2 >= SHIELD_Y
      var si = shield_bunker_at(bx)
      if si >= 0
        var lx = bx - SHIELD_X[si]
        var ry = 0
        while ry < 5 && !kill
          var py = SHIELD_Y + ry
          if py >= top && py <= top + 2
            if shield_cell_alive(si, lx, ry)
              erode_shield(si, lx, ry)
              kill = true
            end
          end
          ry = ry + 1
        end
      end
    end

    if !kill
      var pxi = int(px)
      if bx >= pxi && bx <= pxi + 8 && top + 2 >= PLAYER_Y && top <= 52
        kill = true
        if player_invuln <= 0
          player_invuln = 1300
          add_explosion(px + 4.0, 51.0, 12)
        end
      end
    end

    if kill
      bombs.remove(i)
    else
      i = i + 1
    end
  end
end

def update_playing(dt, dts)
  # UFO saucer across the top lane.
  if saucer_active
    saucer_x = saucer_x + saucer_dir * 24.0 * dts
    if (saucer_dir > 0 && saucer_x > 64.0) || (saucer_dir < 0 && saucer_x < -11.0)
      saucer_active = false
      saucer_timer = 7000 + cw_random(6000)
    end
  else
    saucer_timer = saucer_timer - dt
    if saucer_timer <= 0
      saucer_active = true
      if cw_random(2) == 0
        saucer_dir = 1
        saucer_x = -11.0
      else
        saucer_dir = -1
        saucer_x = 64.0
      end
    end
  end

  # Alien formation marches in 1 px steps, descends 2 px at each edge.
  step_timer = step_timer - dt
  if step_timer <= 0
    step_timer = alien_interval()
    anim = 1 - anim
    var nx = fx + fdir
    if nx < FX_MIN || nx > FX_MAX
      fdir = -fdir
      fy = fy + 2
      if is_overrun()
        trigger_game_over()
        return
      end
    else
      fx = nx
    end
  end

  # Keep auto-aim pointing at something alive.
  if aim_mode == 1 && !saucer_active
    pick_target()
  end
  if aim_mode == 0 && !column_has_alive(aim_col)
    pick_target()
  end
  var aim_px = 27.0
  if aim_mode == 1
    # Lead the saucer: bullet takes ~0.53 s to climb from y=46 to y=11.
    aim_px = int(saucer_x) + 1 + saucer_dir * 13
  else
    aim_px = fx + aim_col * STEP_W
  end
  if aim_px < 1.0
    aim_px = 1.0
  end
  if aim_px > 54.0
    aim_px = 54.0
  end

  # Smooth cannon movement.
  var spd = 42.0 * dts
  if px < aim_px
    px = px + spd
    if px > aim_px
      px = aim_px
    end
  elif px > aim_px
    px = px - spd
    if px < aim_px
      px = aim_px
    end
  end
  if px < 1.0
    px = 1.0
  end
  if px > 54.0
    px = 54.0
  end

  # Fire when aligned and cooldown elapsed.
  if shoot_cd > 0
    shoot_cd = shoot_cd - dt
  end
  if shoot_cd <= 0 && size(bullets) < 2 && px - aim_px <= 1.5 && aim_px - px <= 1.5
    bullets.push([int(px) + 4, 46.0])
    shoot_cd = 480 + cw_random(240)
    pick_target()
  end

  update_bullets(dts)
  if alive_count <= 0
    game_mode = 1
    mode_timer = 1600
    bullets = []
    bombs = []
    saucer_active = false
    saucer_timer = 0
    return
  end

  update_bombs(dts)

  # Alien bombing runs.
  bomb_timer = bomb_timer - dt
  if bomb_timer <= 0
    if size(bombs) < 4
      spawn_bomb()
    end
    var bdel = 620 + cw_random(620)
    if wave > 1
      bdel = bdel - (wave - 1) * 70
      if bdel < 300
        bdel = 300
      end
    end
    bomb_timer = bdel
  end
end

# --- Drawing ----------------------------------------------------------------
def draw_shields()
  var i = 0
  while i < 3
    var col = C_GREEN
    if shield_flash[i] > 0
      col = C_WHITE
    end
    var runs = shield_runs[i]
    var j = 0
    while j < size(runs)
      var r = runs[j]
      cw_fill_rect(SHIELD_X[i] + r[0], SHIELD_Y + r[1], r[2], r[3], col)
      j = j + 1
    end
    i = i + 1
  end
end

def draw_aliens()
  var r = 0
  while r < ROWS
    var y0 = fy + r * ROW_H
    var col = ALIEN_COLORS[r]
    var runs = sprites[r][anim]
    var n = size(runs)
    var c = 0
    while c < COLS
      if aliens[r][c] != 0
        var x0 = fx + c * STEP_W
        var j = 0
        while j < n
          cw_fill_rect(x0 + runs[j], y0 + runs[j + 1], runs[j + 2], runs[j + 3], col)
          j = j + 4
        end
      end
      c = c + 1
    end
    r = r + 1
  end
end

def draw_saucer(now)
  if !saucer_active
    return
  end
  var x0 = int(saucer_x)
  var j = 0
  while j < size(saucer_runs)
    cw_fill_rect(x0 + saucer_runs[j], SAUCER_Y + saucer_runs[j + 1],
                 saucer_runs[j + 2], saucer_runs[j + 3], C_RED)
    j = j + 4
  end
  var lcol = C_YELLOW
  if int(now / 140) % 2 == 0
    lcol = C_WHITE
  end
  cw_fill_rect(x0 + 1, SAUCER_Y + 3, 1, 1, lcol)
  cw_fill_rect(x0 + 4, SAUCER_Y + 3, 1, 1, lcol)
  cw_fill_rect(x0 + 6, SAUCER_Y + 3, 1, 1, lcol)
  cw_fill_rect(x0 + 9, SAUCER_Y + 3, 1, 1, lcol)
end

def draw_player()
  var x0 = int(px)
  var j = 0
  while j < size(player_runs)
    cw_fill_rect(x0 + player_runs[j], PLAYER_Y + player_runs[j + 1],
                 player_runs[j + 2], player_runs[j + 3], C_GREEN)
    j = j + 4
  end
end

def draw_bullets()
  var i = 0
  while i < size(bullets)
    var b = bullets[i]
    cw_fill_rect(b[0], int(b[1]), 1, 3, C_WHITE)
    i = i + 1
  end
end

def draw_bombs()
  var i = 0
  while i < size(bombs)
    var b = bombs[i]
    cw_fill_rect(b[0], int(b[1]), 1, 3, C_BOMB)
    i = i + 1
  end
end

def draw_particles()
  var i = 0
  while i < size(particles)
    var p = particles[i]
    var col = EXP_COLORS[0]
    var frac = p[4] / p[5]
    if frac < 0.62
      col = EXP_COLORS[1]
    end
    if frac < 0.32
      col = EXP_COLORS[2]
    end
    cw_pixel(int(p[0]), int(p[1]), col)
    i = i + 1
  end
end

# Bold 5x7 arcade score digits (2px vertical stems, solid bars).
var AM_DIGITS = [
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

def draw_am_digit(x, y, d, col)
  var rows = AM_DIGITS[d]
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
        cw_fill_rect(x + s0, y + r, c - s0, 1, col)
      else
        c = c + 1
      end
    end
    r = r + 1
  end
end

def draw_hud()
  # Left: 4-digit arcade score. Right: bold arcade HH:MM with blinking colon.
  var sc = score % 10000
  draw_am_digit(2, 1, int(sc / 1000) % 10, C_SCORE)
  draw_am_digit(8, 1, int(sc / 100) % 10, C_SCORE)
  draw_am_digit(14, 1, int(sc / 10) % 10, C_SCORE)
  draw_am_digit(20, 1, sc % 10, C_SCORE)

  var hh = cw_hour()
  var mm = cw_minute()
  draw_am_digit(36, 1, int(hh / 10), C_TIME)
  draw_am_digit(42, 1, hh % 10, C_TIME)
  var cc = C_COLON_DIM
  if (cw_second() % 2) == 0
    cc = C_COLON
  end
  cw_fill_rect(48, 2, 2, 2, cc)
  cw_fill_rect(48, 5, 2, 2, cc)
  draw_am_digit(51, 1, int(mm / 10), C_TIME)
  draw_am_digit(57, 1, mm % 10, C_TIME)
end

def draw_banner(now)
  var t = ""
  var col = C_WHITE
  if game_mode == 1
    t = string.format("WAVE %d", wave + 1)
    if (int(now / 200) % 2) == 0
      col = C_CYAN
    end
  elif game_mode == 2
    t = "GAME OVER"
    if (int(now / 200) % 2) == 0
      col = C_RED
    end
  else
    return
  end
  var tw = cw_text_width(t, 1)
  var x = int((64 - tw) / 2) + 1
  cw_fill_rect(x - 2, 25, tw + 4, 11, C_BLACK)
  cw_text(x, 27, t, col, 1)
end

# --- Entry points -----------------------------------------------------------
def setup()
  last_ms = cw_millis()
  build_sprites()
  score = 0
  wave = 1
  game_mode = 0
  mode_timer = 0
  alive_count = ROWS * COLS
  popup_ms = 0
  player_invuln = 0
  saucer_active = false
  particles = []
  bullets = []
  bombs = []
  spawn_wave()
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

  # Lightweight timers run in every mode.
  update_particles(dts)
  var si = 0
  while si < 3
    if shield_flash[si] > 0
      shield_flash[si] = shield_flash[si] - dt
      if shield_flash[si] < 0
        shield_flash[si] = 0
      end
    end
    si = si + 1
  end
  if popup_ms > 0
    popup_ms = popup_ms - dt
    if popup_ms < 0
      popup_ms = 0
    end
  end
  if player_invuln > 0
    player_invuln = player_invuln - dt
    if player_invuln < 0
      player_invuln = 0
    end
  end

  if game_mode == 0
    update_playing(dt, dts)
  elif game_mode == 1
    mode_timer = mode_timer - dt
    if mode_timer <= 0
      wave = wave + 1
      spawn_wave()
      game_mode = 0
    end
  else
    mode_timer = mode_timer - dt
    if mode_timer <= 0
      score = 0
      wave = 1
      spawn_wave()
      game_mode = 0
    end
  end

  # Render full frame.
  cw_clear(C_BLACK)
  cw_fill_rect(0, 8, 64, 1, C_LINE)
  cw_fill_rect(0, 53, 64, 1, C_LINE)
  draw_shields()
  draw_aliens()
  draw_saucer(now)
  draw_bombs()
  if game_mode != 2
    if player_invuln <= 0 || (int(now / 70) % 2) == 0
      draw_player()
    end
  end
  draw_bullets()
  draw_particles()
  draw_hud()
  if popup_ms > 0
    cw_text(popup_x, 9, string.format("%d", popup_val), C_WHITE, 1)
  end
  draw_banner(now)
end
