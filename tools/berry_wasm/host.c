/* Clockwise Berry WASM host.
 *
 * Embeds the Berry VM and implements the firmware's cw_* drawing/time API
 * against a 64x64 RGB565 framebuffer for the live browser preview in docs/.
 * Drawing semantics intentionally mirror tools/preview_berry.py's host mock.
 */
#include "berry.h"

#include <emscripten/emscripten.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* Keep in sync with the firmware's built-in 5x7 font. */
#include "../../components/clockwise/gfx/glcdfont.c"
#include "../../components/clockwise/clock_digits.h"

/* ---- module table + minimal port hooks (mirrors components/clockwise/berry_glue.c) ---- */

be_extern_native_module(string);
be_extern_native_module(math);
be_extern_native_module(time);
be_extern_native_module(global);
be_extern_native_module(sys);
be_extern_native_module(gc);

BERRY_LOCAL const bntvmodule *const be_module_table[] = {
#if BE_USE_STRING_MODULE
    &be_native_module(string),
#endif
#if BE_USE_MATH_MODULE
    &be_native_module(math),
#endif
#if BE_USE_TIME_MODULE
    &be_native_module(time),
#endif
#if BE_USE_GLOBAL_MODULE
    &be_native_module(global),
#endif
#if BE_USE_SYS_MODULE
    &be_native_module(sys),
#endif
#if BE_USE_GC_MODULE
    &be_native_module(gc),
#endif
    NULL
};

BERRY_API void be_writebuffer(const char *buffer, size_t length) {
  fwrite(buffer, 1, length, stdout);
}

BERRY_API char *be_readstring(char *buffer, size_t size) {
  (void)buffer;
  (void)size;
  return NULL;
}

void *be_fopen(const char *filename, const char *modes) {
  (void)filename;
  (void)modes;
  return NULL;
}

int be_fclose(void *hfile) {
  (void)hfile;
  return 0;
}

size_t be_fwrite(void *hfile, const void *buffer, size_t length) {
  (void)hfile;
  (void)buffer;
  (void)length;
  return 0;
}

size_t be_fread(void *hfile, void *buffer, size_t length) {
  (void)hfile;
  (void)buffer;
  (void)length;
  return 0;
}

char *be_fgets(void *hfile, void *buffer, int size) {
  (void)hfile;
  (void)buffer;
  (void)size;
  return NULL;
}

int be_fseek(void *hfile, long offset) {
  (void)hfile;
  (void)offset;
  return 0;
}

long int be_ftell(void *hfile) {
  (void)hfile;
  return 0;
}

long int be_fflush(void *hfile) {
  (void)hfile;
  return 0;
}

size_t be_fsize(void *hfile) {
  (void)hfile;
  return 0;
}

/* ---- framebuffer + drawing primitives ---- */

#define CW_W 64
#define CW_H 64
#define CW_PIXELS (CW_W * CW_H)

static uint16_t g_fb[CW_PIXELS];
static unsigned char g_font_ok = 0;

static void fb_set(int x, int y, uint16_t c) {
  if (x >= 0 && x < CW_W && y >= 0 && y < CW_H) {
    g_fb[y * CW_W + x] = c;
  }
}

static void fb_clear(uint16_t c) {
  int i;
  for (i = 0; i < CW_PIXELS; i++) {
    g_fb[i] = c;
  }
}

static void fb_fill_rect(int x, int y, int w, int h, uint16_t c) {
  int xx, yy;
  if (w <= 0 || h <= 0) {
    return;
  }
  for (yy = y; yy < y + h; yy++) {
    for (xx = x; xx < x + w; xx++) {
      fb_set(xx, yy, c);
    }
  }
}

static void fb_frame_rect(int x, int y, int w, int h, uint16_t c) {
  fb_fill_rect(x, y, w, 1, c);
  fb_fill_rect(x, y + h - 1, w, 1, c);
  fb_fill_rect(x, y, 1, h, c);
  fb_fill_rect(x + w - 1, y, 1, h, c);
}

static void fb_line(int x0, int y0, int x1, int y1, uint16_t c) {
  int dx = x1 - x0;
  int dy = y1 - y0;
  int sx = 1;
  int sy = 1;
  int err;
  if (dx < 0) {
    dx = -dx;
  }
  if (dy < 0) {
    dy = -dy;
  }
  if (x0 > x1) {
    sx = -1;
  }
  if (y0 > y1) {
    sy = -1;
  }
  err = dx - dy;
  for (;;) {
    int e2;
    fb_set(x0, y0, c);
    if (x0 == x1 && y0 == y1) {
      break;
    }
    e2 = err * 2;
    if (e2 > -dy) {
      err -= dy;
      x0 += sx;
    }
    if (e2 < dx) {
      err += dx;
      y0 += sy;
    }
  }
}

static void fb_circle(int cx, int cy, int r, uint16_t c) {
  int outer, inner, x, y;
  if (r <= 0) {
    fb_set(cx, cy, c);
    return;
  }
  outer = r * r;
  inner = (r - 1) * (r - 1);
  for (y = -r; y <= r; y++) {
    for (x = -r; x <= r; x++) {
      int d = x * x + y * y;
      if (d <= outer && d >= inner) {
        fb_set(cx + x, cy + y, c);
      }
    }
  }
}

static void fb_fill_circle(int cx, int cy, int r, uint16_t c) {
  int outer = r * r;
  int x, y;
  for (y = -r; y <= r; y++) {
    for (x = -r; x <= r; x++) {
      if (x * x + y * y <= outer) {
        fb_set(cx + x, cy + y, c);
      }
    }
  }
}

static void fb_text(int x, int y, const char *t, int color, int sc, int bg) {
  int i, n = (int)strlen(t);
  if (sc <= 0) {
    sc = 1;
  }
  for (i = 0; i < n; i++) {
    unsigned int code = (unsigned char)t[i];
    if (bg >= 0) {
      fb_fill_rect(x + i * 6 * sc, y, 5 * sc, 7 * sc, (uint16_t)bg);
    }
    if (code >= 32 && code <= 126) {
      int col;
      for (col = 0; col < 5; col++) {
        unsigned int bits = font[code * 5 + col];
        int row;
        for (row = 0; row < 7; row++) {
          if (((bits >> row) & 1) != 0) {
            fb_fill_rect(x + (i * 6 + col) * sc, y + row * sc, sc, sc, (uint16_t)color);
          }
        }
      }
    }
  }
}

/* ---- Berry native cw_* API ---- */

static int arg_int(bvm *vm, int idx) {
  if (be_isint(vm, idx)) {
    return (int)be_toint(vm, idx);
  }
  if (be_isreal(vm, idx)) {
    return (int)be_toreal(vm, idx);
  }
  if (be_isbool(vm, idx)) {
    return be_tobool(vm, idx) ? 1 : 0;
  }
  be_raise(vm, "type_error", "number expected");
  return 0;
}

static const char *arg_str(bvm *vm, int idx) {
  if (!be_isstring(vm, idx)) {
    be_raise(vm, "type_error", "string expected");
  }
  return be_tostring(vm, idx);
}

static float arg_real(bvm *vm, int idx) {
  if (be_isint(vm, idx)) {
    return (float)be_toint(vm, idx);
  }
  if (be_isreal(vm, idx)) {
    return (float)be_toreal(vm, idx);
  }
  if (be_isbool(vm, idx)) {
    return be_tobool(vm, idx) ? 1.0f : 0.0f;
  }
  be_raise(vm, "type_error", "number expected");
  return 0.0f;
}

static float clamp_real(float v, float lo, float hi) {
  return v < lo ? lo : (v > hi ? hi : v);
}

static uint16_t rgb565(int r, int g, int b) {
  r = r < 0 ? 0 : (r > 255 ? 255 : r);
  g = g < 0 ? 0 : (g > 255 ? 255 : g);
  b = b < 0 ? 0 : (b > 255 ? 255 : b);
  return (uint16_t)(((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3));
}

/* Read an integer element from a Berry list without leaving anything on the stack. */
static int list_int(bvm *vm, int list_idx, int i) {
  int ok;
  int value;
  be_pushint(vm, (bint)i);
  ok = be_getindex(vm, list_idx) != 0;
  value = ok ? arg_int(vm, -1) : 0;
  be_pop(vm, 2); /* key + result */
  return value;
}

static void require_args(bvm *vm, int n) {
  if (be_top(vm) < n) {
    be_raise(vm, "type_error", "not enough arguments");
  }
}

static int g_hour24 = 0;
static int g_minute = 0;
static int g_second = 0;
static int g_day = 1;
static int g_month = 1;
static int g_weekday = 0;
static int g_use24h = 1;
static unsigned int g_millis = 0;
static unsigned int g_rng = 12345;

static int l_clear(bvm *vm) {
  require_args(vm, 1);
  fb_clear((uint16_t)arg_int(vm, 1));
  be_return_nil(vm);
}

static int l_pixel(bvm *vm) {
  require_args(vm, 3);
  fb_set(arg_int(vm, 1), arg_int(vm, 2), (uint16_t)arg_int(vm, 3));
  be_return_nil(vm);
}

static int l_fill_rect(bvm *vm) {
  require_args(vm, 5);
  fb_fill_rect(arg_int(vm, 1), arg_int(vm, 2), arg_int(vm, 3), arg_int(vm, 4),
               (uint16_t)arg_int(vm, 5));
  be_return_nil(vm);
}

static int l_frame_rect(bvm *vm) {
  require_args(vm, 5);
  fb_frame_rect(arg_int(vm, 1), arg_int(vm, 2), arg_int(vm, 3), arg_int(vm, 4),
                 (uint16_t)arg_int(vm, 5));
  be_return_nil(vm);
}

static int l_line(bvm *vm) {
  require_args(vm, 5);
  fb_line(arg_int(vm, 1), arg_int(vm, 2), arg_int(vm, 3), arg_int(vm, 4),
          (uint16_t)arg_int(vm, 5));
  be_return_nil(vm);
}

static int l_circle(bvm *vm) {
  require_args(vm, 4);
  fb_circle(arg_int(vm, 1), arg_int(vm, 2), arg_int(vm, 3), (uint16_t)arg_int(vm, 4));
  be_return_nil(vm);
}

static int l_fill_circle(bvm *vm) {
  require_args(vm, 4);
  fb_fill_circle(arg_int(vm, 1), arg_int(vm, 2), arg_int(vm, 3),
                 (uint16_t)arg_int(vm, 4));
  be_return_nil(vm);
}

static int l_text(bvm *vm) {
  int x, y, size, bg = -1;
  const char *text;
  require_args(vm, 5);
  x = arg_int(vm, 1);
  y = arg_int(vm, 2);
  text = arg_str(vm, 3);
  size = arg_int(vm, 5);
  if (be_top(vm) >= 6 && !be_isnil(vm, 6)) {
    bg = arg_int(vm, 6);
  }
  fb_text(x, y, text, arg_int(vm, 4), size > 0 ? size : 1, bg);
  be_return_nil(vm);
}

/* cw_text_centered(y, text, color, size [, bg]): horizontal centre of the panel. */
static int l_text_centered(bvm *vm) {
  int y, size, bg = -1, x;
  const char *text;
  require_args(vm, 4);
  y = arg_int(vm, 1);
  text = arg_str(vm, 2);
  size = arg_int(vm, 4);
  if (size <= 0) {
    size = 1;
  }
  if (be_top(vm) >= 5 && !be_isnil(vm, 5)) {
    bg = arg_int(vm, 5);
  }
  x = (CW_W - (int)strlen(text) * 6 * size) / 2;
  fb_text(x, y, text, arg_int(vm, 3), size, bg);
  be_return_nil(vm);
}

/* cw_rgb(r, g, b): 8-bit channels -> RGB565. */
static int l_rgb(bvm *vm) {
  require_args(vm, 3);
  be_pushint(vm, (bint)rgb565(arg_int(vm, 1), arg_int(vm, 2), arg_int(vm, 3)));
  be_return(vm);
}

/* cw_lerp_color(c1, c2, t): RGB565 interpolation, t clamped to [0, 1]. */
static int l_lerp_color(bvm *vm) {
  int c1, c2, r1, g1, b1, r2, g2, b2, r, g, b;
  float t;
  require_args(vm, 3);
  c1 = arg_int(vm, 1);
  c2 = arg_int(vm, 2);
  t = clamp_real(arg_real(vm, 3), 0.0f, 1.0f);
  r1 = (c1 >> 11) & 0x1F;
  g1 = (c1 >> 5) & 0x3F;
  b1 = c1 & 0x1F;
  r2 = (c2 >> 11) & 0x1F;
  g2 = (c2 >> 5) & 0x3F;
  b2 = c2 & 0x1F;
  r = r1 + (int)((r2 - r1) * t);
  g = g1 + (int)((g2 - g1) * t);
  b = b1 + (int)((b2 - b1) * t);
  be_pushint(vm, (bint)((r << 11) | (g << 5) | b));
  be_return(vm);
}

/* cw_scale_color(c, f): scale RGB565 brightness by f clamped to [0, 1]. */
static int l_scale_color(bvm *vm) {
  int c, r, g, b;
  float f;
  require_args(vm, 2);
  c = arg_int(vm, 1);
  f = arg_real(vm, 2);
  if (f < 0.0f) {
    f = 0.0f;
  }
  r = (int)(((c >> 11) & 0x1F) * f);
  g = (int)(((c >> 5) & 0x3F) * f);
  b = (int)((c & 0x1F) * f);
  r = r < 0 ? 0 : (r > 31 ? 31 : r);
  g = g < 0 ? 0 : (g > 63 ? 63 : g);
  b = b < 0 ? 0 : (b > 31 ? 31 : b);
  be_pushint(vm, (bint)((r << 11) | (g << 5) | b));
  be_return(vm);
}

/* cw_hsv(h, s, v): h in degrees, s/v in [0, 1] -> RGB565. */
static int l_hsv(bvm *vm) {
  float h, s, v, c, hp, x, m, r = 0.0f, g = 0.0f, b = 0.0f;
  require_args(vm, 3);
  h = fmodf(arg_real(vm, 1), 360.0f);
  if (h < 0.0f) {
    h += 360.0f;
  }
  s = clamp_real(arg_real(vm, 2), 0.0f, 1.0f);
  v = clamp_real(arg_real(vm, 3), 0.0f, 1.0f);
  c = v * s;
  hp = h / 60.0f;
  x = c * (1.0f - fabsf(fmodf(hp, 2.0f) - 1.0f));
  m = v - c;
  switch ((int)hp) {
    case 0: r = c; g = x; break;
    case 1: r = x; g = c; break;
    case 2: g = c; b = x; break;
    case 3: g = x; b = c; break;
    case 4: r = x; b = c; break;
    default: r = c; b = x; break;
  }
  be_pushint(vm, (bint)rgb565((int)((r + m) * 255.0f + 0.5f),
                              (int)((g + m) * 255.0f + 0.5f),
                              (int)((b + m) * 255.0f + 0.5f)));
  be_return(vm);
}

/* Resolve a Berry list argument to its underlying BE_LIST stack index.
 * Berry list literals are instances of the `list` class with the backing
 * array stored in their hidden `.p` member; native code sees type "instance". */
static int list_arg_index(bvm *vm, int idx, int *pushed) {
  *pushed = 0;
  if (be_islist(vm, idx)) {
    return idx;
  }
  if (be_isinstance(vm, idx)) {
    be_getmember(vm, idx, ".p");
    if (be_islist(vm, -1)) {
      *pushed = 1;
      return be_top(vm);
    }
    be_pop(vm, 1);
  }
  be_raise(vm, "type_error", "list expected");
  return 0;
}

/* cw_draw_rle(x, y, runs [, color]): rectangle-run sprites. */
static int l_draw_rle(bvm *vm) {
  int ox, oy, fixed, fixed_color, stride, n, i, pushed, list_idx;
  require_args(vm, 3);
  ox = arg_int(vm, 1);
  oy = arg_int(vm, 2);
  fixed = be_top(vm) >= 4 && !be_isnil(vm, 4);
  fixed_color = fixed ? arg_int(vm, 4) : -1;
  stride = fixed ? 4 : 5;
  list_idx = list_arg_index(vm, 3, &pushed);
  n = be_data_size(vm, list_idx);
  for (i = 0; i + stride <= n; i += stride) {
    int dx = list_int(vm, list_idx, i);
    int dy = list_int(vm, list_idx, i + 1);
    int w = list_int(vm, list_idx, i + 2);
    int h = list_int(vm, list_idx, i + 3);
    uint16_t color = (uint16_t)(fixed ? fixed_color : list_int(vm, list_idx, i + 4));
    fb_fill_rect(ox + dx, oy + dy, w, h, color);
  }
  if (pushed) {
    be_pop(vm, 1);
  }
  be_return_nil(vm);
}

/* cw_safe_height(): height of the region above the notification overlay strip. */
static int l_safe_height(bvm *vm) {
  int h = CW_H - 10;
  be_pushint(vm, (bint)(h > 0 ? h : 0));
  be_return(vm);
}

static int l_text_width(bvm *vm) {
  const char *text;
  int size;
  require_args(vm, 2);
  text = arg_str(vm, 1);
  size = arg_int(vm, 2);
  if (size <= 0) {
    size = 1;
  }
  be_pushint(vm, (bint)((int)strlen(text) * 6 * size));
  be_return(vm);
}

static void fbFillRect(void *ctx, int x, int y, int w, int h, uint16_t color) {
  (void)ctx;
  fb_fill_rect(x, y, w, h, color);
}

/* cw_digits(style, x, y, value, count, color [, alt]): shared digit renderer. */
static int l_digits(bvm *vm) {
  const char *style;
  int x, y, value, count, has_alt;
  uint16_t color, alt = 0;
  require_args(vm, 6);
  style = arg_str(vm, 1);
  x = arg_int(vm, 2);
  y = arg_int(vm, 3);
  value = arg_int(vm, 4);
  count = arg_int(vm, 5);
  color = (uint16_t)arg_int(vm, 6);
  has_alt = be_top(vm) >= 7 && !be_isnil(vm, 7);
  if (has_alt) {
    alt = (uint16_t)arg_int(vm, 7);
  }
  if (!clock_digits_draw(style, x, y, value, count, color, has_alt, alt, fbFillRect, NULL)) {
    be_raise(vm, "value_error", "unknown digit style");
  }
  be_return_nil(vm);
}

static int l_width(bvm *vm) {
  be_pushint(vm, CW_W);
  be_return(vm);
}

static int l_height(bvm *vm) {
  be_pushint(vm, CW_H);
  be_return(vm);
}

static int l_millis(bvm *vm) {
  be_pushint(vm, (bint)g_millis);
  be_return(vm);
}

static int l_random(bvm *vm) {
  int max = be_top(vm) >= 1 ? arg_int(vm, 1) : 0;
  if (max <= 0) {
    be_pushint(vm, 0);
  } else {
    g_rng = (g_rng * 1103515245u + 12345u) & 0x7fffffffu;
    be_pushint(vm, (bint)((g_rng >> 8) % (unsigned int)max));
  }
  be_return(vm);
}

static int l_log(bvm *vm) {
  require_args(vm, 1);
  (void)arg_str(vm, 1);
  be_return_nil(vm);
}

static int l_hour(bvm *vm) {
  int hour = g_hour24;
  if (!g_use24h) {
    hour %= 12;
    if (hour == 0) {
      hour = 12;
    }
  }
  be_pushint(vm, (bint)hour);
  be_return(vm);
}

/* cw_clock_text([sep] [, with_seconds]): current display time as "HH:MM"
 * (or "HH:MM:SS"), honouring the 24h/12h setting. */
static int l_clock_text(bvm *vm) {
  const char *sep = ":";
  int with_seconds = 0;
  int h, m, s;
  char buf[32];
  if (be_top(vm) >= 1 && !be_isnil(vm, 1)) {
    sep = arg_str(vm, 1);
  }
  if (be_top(vm) >= 2 && !be_isnil(vm, 2)) {
    with_seconds = arg_int(vm, 2) != 0;
  }
  h = g_hour24;
  if (!g_use24h) {
    h %= 12;
    if (h == 0) {
      h = 12;
    }
  }
  m = g_minute;
  s = g_second;
  if (with_seconds) {
    snprintf(buf, sizeof(buf), "%02d%s%02d%s%02d", h, sep, m, sep, s);
  } else {
    snprintf(buf, sizeof(buf), "%02d%s%02d", h, sep, m);
  }
  be_pushstring(vm, buf);
  be_return(vm);
}

/* cw_ampm(): "AM"/"PM" in 12h mode, empty string in 24h mode. */
static int l_ampm(bvm *vm) {
  if (g_use24h) {
    be_pushstring(vm, "");
  } else {
    be_pushstring(vm, g_hour24 >= 12 ? "PM" : "AM");
  }
  be_return(vm);
}

static int l_hour24(bvm *vm) {
  be_pushint(vm, (bint)g_hour24);
  be_return(vm);
}

static int l_is_24h(bvm *vm) {
  be_pushbool(vm, g_use24h != 0);
  be_return(vm);
}

static int l_is_pm(bvm *vm) {
  be_pushbool(vm, g_hour24 >= 12);
  be_return(vm);
}

static int l_minute(bvm *vm) {
  be_pushint(vm, (bint)g_minute);
  be_return(vm);
}

static int l_second(bvm *vm) {
  be_pushint(vm, (bint)g_second);
  be_return(vm);
}

static int l_day(bvm *vm) {
  be_pushint(vm, (bint)g_day);
  be_return(vm);
}

static int l_month(bvm *vm) {
  be_pushint(vm, (bint)g_month);
  be_return(vm);
}

static int l_weekday(bvm *vm) {
  be_pushint(vm, (bint)g_weekday);
  be_return(vm);
}

/* ---- VM lifecycle ---- */

static bvm *g_vm = NULL;
static int g_broken = 0;
static char g_error[512];

static void set_error(const char *msg) {
  if (!msg) {
    msg = "unknown error";
  }
  snprintf(g_error, sizeof(g_error), "%s", msg);
}

static int call_global(const char *fn, int optional) {
  int res;
  if (g_broken || !g_vm) {
    return 0;
  }
  if (!be_getglobal(g_vm, fn)) {
    be_pop(g_vm, 1);
    if (!optional) {
      snprintf(g_error, sizeof(g_error), "missing '%s()' function", fn);
      g_broken = 1;
    }
    return optional ? 1 : 0;
  }
  res = be_pcall(g_vm, 0);
  if (res != 0) {
    const char *err = be_tostring(g_vm, -1);
    snprintf(g_error, sizeof(g_error), "%s() error: %s", fn, err ? err : "?");
    g_broken = 1;
    be_pop(g_vm, 1);
    return 0;
  }
  be_pop(g_vm, 1);
  return 1;
}

EMSCRIPTEN_KEEPALIVE
void cw_set_time(int hour24, int minute, int second, int day, int month, int weekday,
                 int use24h, double millis) {
  g_hour24 = hour24;
  g_minute = minute;
  g_second = second;
  g_day = day;
  g_month = month;
  g_weekday = weekday;
  g_use24h = use24h ? 1 : 0;
  g_millis = (unsigned int)((long long)millis & 0xffffffffLL);
}

EMSCRIPTEN_KEEPALIVE
int cw_load(const char *source) {
  int res;
  bvm *vm;

  if (g_vm) {
    be_vm_delete(g_vm);
    g_vm = NULL;
  }
  g_broken = 0;
  g_error[0] = '\0';
  g_rng = 12345u;
  fb_clear(0);
  (void)g_font_ok;

  g_vm = be_vm_new();
  vm = g_vm;
  if (!vm) {
    set_error("unable to create Berry VM");
    g_broken = 1;
    return 1;
  }

  be_regfunc(vm, "cw_clear", l_clear);
  be_regfunc(vm, "cw_pixel", l_pixel);
  be_regfunc(vm, "cw_fill_rect", l_fill_rect);
  be_regfunc(vm, "cw_frame_rect", l_frame_rect);
  be_regfunc(vm, "cw_line", l_line);
  be_regfunc(vm, "cw_circle", l_circle);
  be_regfunc(vm, "cw_fill_circle", l_fill_circle);
  be_regfunc(vm, "cw_text", l_text);
  be_regfunc(vm, "cw_text_width", l_text_width);
  be_regfunc(vm, "cw_digits", l_digits);
  be_regfunc(vm, "cw_width", l_width);
  be_regfunc(vm, "cw_height", l_height);
  be_regfunc(vm, "cw_millis", l_millis);
  be_regfunc(vm, "cw_random", l_random);
  be_regfunc(vm, "cw_log", l_log);
  be_regfunc(vm, "cw_hour", l_hour);
  be_regfunc(vm, "cw_hour24", l_hour24);
  be_regfunc(vm, "cw_is_24h", l_is_24h);
  be_regfunc(vm, "cw_is_pm", l_is_pm);
  be_regfunc(vm, "cw_clock_text", l_clock_text);
  be_regfunc(vm, "cw_ampm", l_ampm);
  be_regfunc(vm, "cw_minute", l_minute);
  be_regfunc(vm, "cw_second", l_second);
  be_regfunc(vm, "cw_day", l_day);
  be_regfunc(vm, "cw_month", l_month);
  be_regfunc(vm, "cw_weekday", l_weekday);
  be_regfunc(vm, "cw_rgb", l_rgb);
  be_regfunc(vm, "cw_lerp_color", l_lerp_color);
  be_regfunc(vm, "cw_scale_color", l_scale_color);
  be_regfunc(vm, "cw_hsv", l_hsv);
  be_regfunc(vm, "cw_draw_rle", l_draw_rle);
  be_regfunc(vm, "cw_text_centered", l_text_centered);
  be_regfunc(vm, "cw_safe_height", l_safe_height);

  res = be_loadbuffer(vm, "script", source, strlen(source));
  if (res == 0) {
    res = be_pcall(vm, 0);
  }
  if (res != 0) {
    const char *err = be_tostring(vm, -1);
    set_error(err ? err : "compile error");
    be_pop(vm, 1);
    g_broken = 1;
    return 1;
  }
  be_pop(vm, 1); /* result of top-level chunk */

  if (!call_global("setup", 1)) {
    return 1;
  }
  return 0;
}

EMSCRIPTEN_KEEPALIVE
int cw_update(void) {
  if (g_broken || !g_vm) {
    if (!g_error[0]) {
      set_error("script not loaded");
    }
    return 1;
  }
  if (!call_global("update", 0)) {
    return 1;
  }
  return 0;
}

EMSCRIPTEN_KEEPALIVE
uint16_t *cw_fb(void) {
  return g_fb;
}

EMSCRIPTEN_KEEPALIVE
const char *cw_error(void) {
  return g_error;
}
