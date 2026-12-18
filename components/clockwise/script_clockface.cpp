#include "script_clockface.h"
#include "script_storage.h"
#include "clockwise_component.h"

#include "esphome/core/log.h"
#include "esp_random.h"
#include "esp_heap_caps.h"
#include "berry.h"
#ifdef ESP_PLATFORM
#include <Arduino.h>  // millis() via arduino_compat shim on esp-idf builds
#endif

#include <cstring>

static const char *TAG = "clockwise.script";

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

const char *argStr(bvm *vm, int idx) {
  if (!be_isstring(vm, idx))
    be_raise(vm, "type_error", "string expected");
  return be_tostring(vm, idx);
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
  int bg = be_top(vm) >= 6 ? argInt(vm, 6) : -1;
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
  be_return_nil(vm);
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
int l_hour(bvm *vm) {
  CWDateTime *dt = g_rt ? g_rt->dt : nullptr;
  int hour = dt ? dt->getHour() : 0;
  if (dt && !dt->is24hFormat()) {
    hour %= 12;
    if (hour == 0)
      hour = 12;
  }
  be_pushint(vm, (bint) hour);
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
  be_regfunc(vm, "cw_width", l_width);
  be_regfunc(vm, "cw_height", l_height);
  be_regfunc(vm, "cw_millis", l_millis);
  be_regfunc(vm, "cw_random", l_random);
  be_regfunc(vm, "cw_log", l_log);
  be_regfunc(vm, "cw_hour", l_hour);
  be_regfunc(vm, "cw_hour24", l_hour24);
  be_regfunc(vm, "cw_is_24h", l_is_24h);
  be_regfunc(vm, "cw_is_pm", l_is_pm);
  be_regfunc(vm, "cw_minute", l_minute);
  be_regfunc(vm, "cw_second", l_second);
  be_regfunc(vm, "cw_day", l_day);
  be_regfunc(vm, "cw_month", l_month);
  be_regfunc(vm, "cw_weekday", l_weekday);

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
