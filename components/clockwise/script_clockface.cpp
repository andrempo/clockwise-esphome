#include "script_clockface.h"
#include "script_storage.h"
#include "clockwise_component.h"
#include "clock_digits.h"

#include "esphome/core/log.h"
#include "esp_random.h"
#include "esp_heap_caps.h"
#include "berry.h"
#ifdef ESP_PLATFORM
#include <Arduino.h>  // millis() via arduino_compat shim on esp-idf builds
#endif

#include <cmath>
#include <cstdio>
#include <cstring>

static const char *TAG = "clockwise.script";

// Height of the notification overlay drawn at the bottom of the panel.
// Keep in sync with ClockwiseComponent::renderNotification_().
static constexpr int kNotificationOverlayHeight = 10;

namespace {

struct ScriptRuntime {
  bvm *vm{nullptr};
  CWDateTime *dt{nullptr};
  esphome::clockwise_component::ESPHomeGFXWrapper *display{nullptr};
  GFXcanvas16 *canvas{nullptr};
  std::string name;
  bool broken{false};
};

// Only one script face is active at a time; a fresh VM is created on setup().
ScriptRuntime *g_rt = nullptr;

GFXcanvas16 *ensureCanvas(ScriptRuntime &rt) {
  if (!rt.display)
    return nullptr;
  int16_t w = rt.display->width();
  int16_t h = rt.display->height();
  if (w <= 0 || h <= 0)
    return nullptr;
  if (!rt.canvas || rt.canvas->width() != w || rt.canvas->height() != h) {
    delete rt.canvas;
    rt.canvas = new GFXcanvas16((uint16_t) w, (uint16_t) h);
  }
  return rt.canvas;
}

int argInt(bvm *vm, int idx) {
  if (be_isint(vm, idx))
    return (int) be_toint(vm, idx);
  if (be_isreal(vm, idx))
    return (int) be_toreal(vm, idx);
  if (be_isbool(vm, idx))
    return be_tobool(vm, idx) ? 1 : 0;
  be_raise(vm, "type_error", "number expected");
  return 0;
}

float argReal(bvm *vm, int idx) {
  if (be_isint(vm, idx))
    return (float) be_toint(vm, idx);
  if (be_isreal(vm, idx))
    return (float) be_toreal(vm, idx);
  if (be_isbool(vm, idx))
    return be_tobool(vm, idx) ? 1.0f : 0.0f;
  be_raise(vm, "type_error", "number expected");
  return 0.0f;
}

const char *argStr(bvm *vm, int idx) {
  if (!be_isstring(vm, idx))
    be_raise(vm, "type_error", "string expected");
  return be_tostring(vm, idx);
}

float clampReal(float v, float lo, float hi) {
  return v < lo ? lo : (v > hi ? hi : v);
}

uint16_t rgb565(int r, int g, int b) {
  r = r < 0 ? 0 : (r > 255 ? 255 : r);
  g = g < 0 ? 0 : (g > 255 ? 255 : g);
  b = b < 0 ? 0 : (b > 255 ? 255 : b);
  return (uint16_t) (((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3));
}

// Read an integer element from a Berry list without leaving anything on the stack.
int listInt(bvm *vm, int list_idx, int i) {
  be_pushint(vm, (bint) i);
  bool ok = be_getindex(vm, list_idx);
  int value = ok ? argInt(vm, -1) : 0;
  be_pop(vm, 2);  // key + result
  return value;
}

void requireArgs(bvm *vm, int n) {
  if (be_top(vm) < n)
    be_raise(vm, "type_error", "not enough arguments");
}

Adafruit_GFX *gfx(bvm *vm) {
  if (!g_rt)
    be_raise(vm, "value_error", "display not ready");
  GFXcanvas16 *canvas = ensureCanvas(*g_rt);
  if (!canvas || !canvas->getBuffer())
    be_raise(vm, "value_error", "display not ready");
  return canvas;
}

void gfxFillRect(void *ctx, int x, int y, int w, int h, uint16_t color) {
  static_cast<Adafruit_GFX *>(ctx)->fillRect((int16_t) x, (int16_t) y, (int16_t) w,
                                              (int16_t) h, color);
}


void drawTextAt(bvm *vm, int16_t x, int16_t y, const char *text, uint16_t color, int size, int bg) {
  Adafruit_GFX *g = gfx(vm);
  g->setFont(nullptr);
  g->setTextWrap(false);
  g->setTextSize(size > 0 ? size : 1);
  if (bg >= 0)
    g->setTextColor(color, (uint16_t) bg);
  else
    g->setTextColor(color);
  g->setCursor(x, y);
  g->print(text);
}

int l_clear(bvm *vm) {
  requireArgs(vm, 1);
  gfx(vm)->fillScreen((uint16_t) argInt(vm, 1));
  be_return_nil(vm);
}

int l_pixel(bvm *vm) {
  requireArgs(vm, 3);
  gfx(vm)->drawPixel((int16_t) argInt(vm, 1), (int16_t) argInt(vm, 2), (uint16_t) argInt(vm, 3));
  be_return_nil(vm);
}

int l_fill_rect(bvm *vm) {
  requireArgs(vm, 5);
  gfx(vm)->fillRect((int16_t) argInt(vm, 1), (int16_t) argInt(vm, 2), (int16_t) argInt(vm, 3),
                    (int16_t) argInt(vm, 4), (uint16_t) argInt(vm, 5));
  be_return_nil(vm);
}

int l_frame_rect(bvm *vm) {
  requireArgs(vm, 5);
  gfx(vm)->drawRect((int16_t) argInt(vm, 1), (int16_t) argInt(vm, 2), (int16_t) argInt(vm, 3),
                    (int16_t) argInt(vm, 4), (uint16_t) argInt(vm, 5));
  be_return_nil(vm);
}

int l_line(bvm *vm) {
  requireArgs(vm, 5);
  gfx(vm)->drawLine((int16_t) argInt(vm, 1), (int16_t) argInt(vm, 2), (int16_t) argInt(vm, 3),
                    (int16_t) argInt(vm, 4), (uint16_t) argInt(vm, 5));
  be_return_nil(vm);
}

int l_circle(bvm *vm) {
  requireArgs(vm, 4);
  gfx(vm)->drawCircle((int16_t) argInt(vm, 1), (int16_t) argInt(vm, 2), (int16_t) argInt(vm, 3),
                      (uint16_t) argInt(vm, 4));
  be_return_nil(vm);
}

int l_fill_circle(bvm *vm) {
  requireArgs(vm, 4);
  gfx(vm)->fillCircle((int16_t) argInt(vm, 1), (int16_t) argInt(vm, 2), (int16_t) argInt(vm, 3),
                      (uint16_t) argInt(vm, 4));
  be_return_nil(vm);
}

// cw_text(x, y, text, color, size [, bg]) on the built-in 5x7 font.
int l_text(bvm *vm) {
  requireArgs(vm, 5);
  int16_t x = (int16_t) argInt(vm, 1);
  int16_t y = (int16_t) argInt(vm, 2);
  const char *text = argStr(vm, 3);
  uint16_t color = (uint16_t) argInt(vm, 4);
  int size = argInt(vm, 5);
  int bg = be_top(vm) >= 6 && !be_isnil(vm, 6) ? argInt(vm, 6) : -1;
  drawTextAt(vm, x, y, text, color, size, bg);
  be_return_nil(vm);
}

// cw_text_centered(y, text, color, size [, bg]): horizontal centre of the panel.
int l_text_centered(bvm *vm) {
  requireArgs(vm, 4);
  int16_t y = (int16_t) argInt(vm, 1);
  const char *text = argStr(vm, 2);
  uint16_t color = (uint16_t) argInt(vm, 3);
  int size = argInt(vm, 4);
  if (size <= 0)
    size = 1;
  int bg = be_top(vm) >= 5 && !be_isnil(vm, 5) ? argInt(vm, 5) : -1;
  Adafruit_GFX *g = gfx(vm);
  int16_t x = (int16_t) ((g->width() - (int) strlen(text) * 6 * size) / 2);
  drawTextAt(vm, x, y, text, color, size, bg);
  be_return_nil(vm);
}

// cw_rgb(r, g, b): 8-bit channels -> RGB565.
int l_rgb(bvm *vm) {
  requireArgs(vm, 3);
  be_pushint(vm, (bint) rgb565(argInt(vm, 1), argInt(vm, 2), argInt(vm, 3)));
  be_return(vm);
}

// cw_lerp_color(c1, c2, t): RGB565 interpolation, t clamped to [0, 1].
int l_lerp_color(bvm *vm) {
  requireArgs(vm, 3);
  int c1 = argInt(vm, 1);
  int c2 = argInt(vm, 2);
  float t = clampReal(argReal(vm, 3), 0.0f, 1.0f);
  int r1 = (c1 >> 11) & 0x1F, g1 = (c1 >> 5) & 0x3F, b1 = c1 & 0x1F;
  int r2 = (c2 >> 11) & 0x1F, g2 = (c2 >> 5) & 0x3F, b2 = c2 & 0x1F;
  int r = r1 + (int) ((r2 - r1) * t);
  int g = g1 + (int) ((g2 - g1) * t);
  int b = b1 + (int) ((b2 - b1) * t);
  be_pushint(vm, (bint) ((r << 11) | (g << 5) | b));
  be_return(vm);
}

// cw_scale_color(c, f): scale RGB565 brightness by f clamped to [0, 1].
int l_scale_color(bvm *vm) {
  requireArgs(vm, 2);
  int c = argInt(vm, 1);
  float f = argReal(vm, 2);
  if (f < 0.0f)
    f = 0.0f;
  int r = (int) (((c >> 11) & 0x1F) * f);
  int g = (int) (((c >> 5) & 0x3F) * f);
  int b = (int) ((c & 0x1F) * f);
  r = r < 0 ? 0 : (r > 31 ? 31 : r);
  g = g < 0 ? 0 : (g > 63 ? 63 : g);
  b = b < 0 ? 0 : (b > 31 ? 31 : b);
  be_pushint(vm, (bint) ((r << 11) | (g << 5) | b));
  be_return(vm);
}

// cw_hsv(h, s, v): h in degrees, s/v in [0, 1] -> RGB565.
int l_hsv(bvm *vm) {
  requireArgs(vm, 3);
  float h = fmodf(argReal(vm, 1), 360.0f);
  if (h < 0.0f)
    h += 360.0f;
  float s = clampReal(argReal(vm, 2), 0.0f, 1.0f);
  float v = clampReal(argReal(vm, 3), 0.0f, 1.0f);
  float c = v * s;
  float hp = h / 60.0f;
  float x = c * (1.0f - fabsf(fmodf(hp, 2.0f) - 1.0f));
  float m = v - c;
  float r = 0.0f, g = 0.0f, b = 0.0f;
  switch ((int) hp) {
    case 0: r = c; g = x; break;
    case 1: r = x; g = c; break;
    case 2: g = c; b = x; break;
    case 3: g = x; b = c; break;
    case 4: r = x; b = c; break;
    default: r = c; b = x; break;
  }
  be_pushint(vm, (bint) rgb565((int) ((r + m) * 255.0f + 0.5f), (int) ((g + m) * 255.0f + 0.5f),
                               (int) ((b + m) * 255.0f + 0.5f)));
  be_return(vm);
}

// cw_draw_rle(x, y, runs [, color]) draws rectangle-run sprites.
// With color: flat runs of 4 ints [dx, dy, w, h, ...].
// Without color: flat runs of 5 ints [dx, dy, w, h, color, ...].
int l_draw_rle(bvm *vm) {
  requireArgs(vm, 3);
  int ox = argInt(vm, 1);
  int oy = argInt(vm, 2);
  bool fixed = be_top(vm) >= 4 && !be_isnil(vm, 4);
  int fixed_color = fixed ? argInt(vm, 4) : -1;
  int stride = fixed ? 4 : 5;

  // Berry list literals are instances of the `list` class (`instance list`)
  // whose backing BE_LIST lives in the hidden `.p` member. Unwrap it so
  // be_data_size()/be_getindex() can read the runs.
  int list_idx = 3;
  bool pushed_list = false;
  if (!be_islist(vm, list_idx)) {
    if (be_isinstance(vm, list_idx)) {
      be_getmember(vm, list_idx, ".p");
      if (be_islist(vm, -1)) {
        pushed_list = true;
        list_idx = be_top(vm);
      } else {
        be_pop(vm, 1);
      }
    }
    if (!pushed_list)
      be_raise(vm, "type_error", "list expected");
  }

  int n = be_data_size(vm, list_idx);
  Adafruit_GFX *g = gfx(vm);
  for (int i = 0; i + stride <= n; i += stride) {
    int dx = listInt(vm, list_idx, i);
    int dy = listInt(vm, list_idx, i + 1);
    int w = listInt(vm, list_idx, i + 2);
    int h = listInt(vm, list_idx, i + 3);
    uint16_t color = (uint16_t) (fixed ? fixed_color : listInt(vm, list_idx, i + 4));
    g->fillRect((int16_t) (ox + dx), (int16_t) (oy + dy), (int16_t) w, (int16_t) h, color);
  }
  if (pushed_list)
    be_pop(vm, 1);
  be_return_nil(vm);
}

// cw_safe_height(): height of the region where critical info stays visible
// (excludes the bottom notification overlay strip).
int l_safe_height(bvm *vm) {
  int h = gfx(vm)->height() - kNotificationOverlayHeight;
  be_pushint(vm, (bint) (h > 0 ? h : 0));
  be_return(vm);
}

int l_text_width(bvm *vm) {
  requireArgs(vm, 2);
  const char *text = argStr(vm, 1);
  int size = argInt(vm, 2);
  if (size <= 0)
    size = 1;
  be_pushint(vm, (bint) ((int) strlen(text) * 6 * size));
  be_return(vm);
}

// cw_digits(style, x, y, value, count, color [, alt]): draw zero-padded decimal
// digits in a shared style.  `alt` is the drop-shadow colour for bitmap styles
// or the unlit-segment colour for seven-segment styles.
int l_digits(bvm *vm) {
  requireArgs(vm, 6);
  const char *style = argStr(vm, 1);
  int x = argInt(vm, 2);
  int y = argInt(vm, 3);
  int value = argInt(vm, 4);
  int count = argInt(vm, 5);
  uint16_t color = (uint16_t) argInt(vm, 6);
  bool has_alt = be_top(vm) >= 7 && !be_isnil(vm, 7);
  uint16_t alt = has_alt ? (uint16_t) argInt(vm, 7) : 0;
  Adafruit_GFX *g = gfx(vm);
  if (!clock_digits_draw(style, x, y, value, count, color, has_alt ? 1 : 0, alt, gfxFillRect, g))
    be_raise(vm, "value_error", "unknown digit style");
  be_return_nil(vm);
}

int l_width(bvm *vm) {
  be_pushint(vm, gfx(vm)->width());
  be_return(vm);
}

int l_height(bvm *vm) {
  be_pushint(vm, gfx(vm)->height());
  be_return(vm);
}

int l_millis(bvm *vm) {
  be_pushint(vm, (bint) millis());
  be_return(vm);
}

int l_random(bvm *vm) {
  int max = be_top(vm) >= 1 ? argInt(vm, 1) : 0;
  if (max <= 0) {
    be_pushint(vm, 0);
  } else {
    be_pushint(vm, (bint) (esp_random() % (uint32_t) max));
  }
  be_return(vm);
}

int l_log(bvm *vm) {
  requireArgs(vm, 1);
  const char *text = argStr(vm, 1);
  ESP_LOGI(TAG, "[%s] %s", g_rt ? g_rt->name.c_str() : "?", text);
  be_return_nil(vm);
}

#define TIME_GETTER(fn, method)                                 \
  int fn(bvm *vm) {                                             \
    CWDateTime *dt = g_rt ? g_rt->dt : nullptr;                 \
    be_pushint(vm, dt ? dt->method() : 0);                      \
    be_return(vm);                                              \
  }

// cw_hour() is the display hour: 0..23 in 24h mode, 1..12 in 12h mode.
// Scripts using the hour for day/night or math should call cw_hour24().
int displayHour(CWDateTime *dt) {
  int hour = dt ? dt->getHour() : 0;
  if (dt && !dt->is24hFormat()) {
    hour %= 12;
    if (hour == 0)
      hour = 12;
  }
  return hour;
}

int l_hour(bvm *vm) {
  be_pushint(vm, (bint) displayHour(g_rt ? g_rt->dt : nullptr));
  be_return(vm);
}

// cw_clock_text([sep] [, with_seconds]): current display time as "HH:MM"
// (or "HH:MM:SS"), honouring the 24h/12h setting.
int l_clock_text(bvm *vm) {
  const char *sep = ":";
  if (be_top(vm) >= 1 && !be_isnil(vm, 1))
    sep = argStr(vm, 1);
  bool with_seconds = false;
  if (be_top(vm) >= 2 && !be_isnil(vm, 2))
    with_seconds = argInt(vm, 2) != 0;
  CWDateTime *dt = g_rt ? g_rt->dt : nullptr;
  int h = displayHour(dt);
  int m = dt ? dt->getMinute() : 0;
  int s = dt ? dt->getSecond() : 0;
  char buf[32];
  if (with_seconds)
    snprintf(buf, sizeof(buf), "%02d%s%02d%s%02d", h, sep, m, sep, s);
  else
    snprintf(buf, sizeof(buf), "%02d%s%02d", h, sep, m);
  be_pushstring(vm, buf);
  be_return(vm);
}

// cw_ampm(): "AM"/"PM" in 12h mode, empty string in 24h mode.
int l_ampm(bvm *vm) {
  CWDateTime *dt = g_rt ? g_rt->dt : nullptr;
  if (!dt || dt->is24hFormat())
    be_pushstring(vm, "");
  else
    be_pushstring(vm, dt->getHour() >= 12 ? "PM" : "AM");
  be_return(vm);
}

int l_hour24(bvm *vm) {
  CWDateTime *dt = g_rt ? g_rt->dt : nullptr;
  be_pushint(vm, (bint) (dt ? dt->getHour() : 0));
  be_return(vm);
}

int l_is_24h(bvm *vm) {
  CWDateTime *dt = g_rt ? g_rt->dt : nullptr;
  be_pushbool(vm, dt ? dt->is24hFormat() : btrue);
  be_return(vm);
}

int l_is_pm(bvm *vm) {
  CWDateTime *dt = g_rt ? g_rt->dt : nullptr;
  be_pushbool(vm, dt ? (dt->getHour() >= 12) : bfalse);
  be_return(vm);
}

TIME_GETTER(l_minute, getMinute)
TIME_GETTER(l_second, getSecond)
TIME_GETTER(l_day, getDay)
TIME_GETTER(l_month, getMonth)
TIME_GETTER(l_weekday, getWeekday)
#undef TIME_GETTER

void destroyRuntime() {
  if (g_rt) {
    if (g_rt->vm)
      be_vm_delete(g_rt->vm);
    delete g_rt->canvas;
    delete g_rt;
    g_rt = nullptr;
  }
}

bool callGlobal(ScriptRuntime &rt, const char *fn, bool optional) {
  if (rt.broken || !rt.vm)
    return false;
  bvm *vm = rt.vm;
  if (!be_getglobal(vm, fn)) {
    be_pop(vm, 1);
    if (!optional) {
      ESP_LOGE(TAG, "[%s] missing '%s()' function", rt.name.c_str(), fn);
      rt.broken = true;
    }
    return false;
  }
  int res = be_pcall(vm, 0);
  if (res != 0) {
    const char *err = be_tostring(vm, -1);
    ESP_LOGE(TAG, "[%s] %s() error: %s", rt.name.c_str(), fn, err ? err : "?");
    rt.broken = true;
  }
  be_pop(vm, 1);
  return res == 0;
}

// Berry's public be_loadbuffer() needs the whole source contiguous in RAM.
// After WiFi/HUB75/lwIP init the ESP32 heap is fragmented (largest free block
// can be ~14 KB), so a multi-KB std::string allocation throws std::bad_alloc
// and aborts. Stream the script from littlefs straight into Berry's parser
// instead using the internal streaming entry point (same as be_loadfile).
extern "C" int be_protectedparser(bvm *vm, const char *fname, const char *(*reader)(void *, size_t *),
                                  void *data, bbool islocal);

static const char *scriptSourceReader(void *data, size_t *size) {
  return ScriptStorage::instance().readScriptChunk(*static_cast<ScriptReader *>(data), size);
}

void startRuntime(const std::string &name, const std::string &filename,
                  esphome::clockwise_component::ESPHomeGFXWrapper *gfx_ptr, CWDateTime *dt) {
  destroyRuntime();
  ESP_LOGI(TAG, "[%s] heap start free=%u largest=%u", name.c_str(),
           (unsigned) heap_caps_get_free_size(MALLOC_CAP_8BIT),
           (unsigned) heap_caps_get_largest_free_block(MALLOC_CAP_8BIT));

  ScriptReader reader;
  if (!ScriptStorage::instance().openScriptReader(filename, reader)) {
    ESP_LOGE(TAG, "[%s] unable to open script '%s'", name.c_str(), filename.c_str());
    return;
  }

  g_rt = new ScriptRuntime();
  g_rt->name = name;
  g_rt->display = gfx_ptr;
  g_rt->dt = dt;
  ensureCanvas(*g_rt);
  g_rt->vm = be_vm_new();
  bvm *vm = g_rt->vm;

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

  int res = be_protectedparser(vm, filename.c_str(), scriptSourceReader, &reader, bfalse);
  ScriptStorage::instance().closeScriptReader(reader);
  if (res == 0)
    res = be_pcall(vm, 0);
  if (res != 0) {
    const char *err = be_tostring(vm, -1);
    ESP_LOGE(TAG, "[%s] compile error (%d): %s", name.c_str(), res, err ? err : "?");
    be_pop(vm, 1);
    g_rt->broken = true;
    if (res == BE_MALLOC_FAIL) {
      // An OOM during parsing can leave the GC list inconsistent and
      // be_vm_delete() then asserts/double-frees (reboot loop). Leak this VM
      // rather than crashing; the next face creates a fresh one.
      g_rt->vm = nullptr;
    }
    return;
  }
  be_pop(vm, 1);  // result of top-level chunk

  callGlobal(*g_rt, "setup", true);
  ESP_LOGI(TAG, "[%s] loaded script '%s' free=%u largest=%u", name.c_str(), filename.c_str(),
           (unsigned) heap_caps_get_free_size(MALLOC_CAP_8BIT),
           (unsigned) heap_caps_get_largest_free_block(MALLOC_CAP_8BIT));
}

void updateRuntime() {
  if (!g_rt || g_rt->broken || !g_rt->vm)
    return;
  if (!callGlobal(*g_rt, "update", false))
    return;
  if (g_rt->canvas && g_rt->canvas->getBuffer() && g_rt->display) {
    g_rt->display->blitRGB565(0, 0, g_rt->canvas->width(), g_rt->canvas->height(), g_rt->canvas->getBuffer());
  }
}

}  // namespace

void ScriptClockface::setup(CWDateTime *dateTime) {
  startRuntime(_name, _filename, _gfx, dateTime);
}

void ScriptClockface::update() {
  updateRuntime();
}
