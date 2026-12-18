#pragma once

#include "esphome/core/component.h"
#include "esphome/core/preferences.h"
#include "esphome/components/display/display.h"
#include "esphome/components/time/real_time_clock.h"
#include "CWDateTime.h"
#include "CWDateTimeESPTime.h"
#include "clockface_manager.h"
#include <Adafruit_GFX.h>
#include <string>

namespace esphome {
namespace clockwise_component {

class ESPHomeGFXWrapper : public Adafruit_GFX {
 private:
  esphome::display::Display* display_;
 public:
  ESPHomeGFXWrapper(esphome::display::Display* display, int16_t w, int16_t h)
    : Adafruit_GFX(w, h), display_(display) {}

  void syncSize() {
    if (!display_)
      return;
    WIDTH = _width = display_->get_width();
    HEIGHT = _height = display_->get_height();
  }
  bool sizeValid() const { return _width > 0 && _height > 0; }

  // Snapshot of all mutable Adafruit_GFX text state (all protected base members).
  struct TextState {
    const GFXfont *font;
    uint8_t sx;
    uint8_t sy;
    uint16_t fg;
    uint16_t bg;
    bool wrap;
  };
  TextState saveTextState() const {
    return TextState{gfxFont, textsize_x, textsize_y, textcolor, textbgcolor, wrap};
  }
  void restoreTextState(const TextState &s) {
    setFont(s.font);
    textsize_x = s.sx;
    textsize_y = s.sy;
    textcolor = s.fg;
    textbgcolor = s.bg;
    wrap = s.wrap;
  }

  void drawPixel(int16_t x, int16_t y, uint16_t color) override {
    // Unpack RGB565 and draw using ESPHome's Display API
    uint8_t r = (color >> 11) & 0x1F;
    uint8_t g = (color >> 5) & 0x3F;
    uint8_t b = color & 0x1F;

    // Scale 5-bit and 6-bit colors to 8-bit
    r = (r * 255) / 31;
    g = (g * 255) / 63;
    b = (b * 255) / 31;

    if (display_) {
      display_->draw_pixel_at(x, y, esphome::Color(r, g, b));
    }
  }

  void blitRGB565(int16_t x, int16_t y, int16_t w, int16_t h, const uint16_t *pixels) {
    if (!display_ || !pixels || w <= 0 || h <= 0)
      return;
    display_->draw_pixels_at(
        x, y, w, h, reinterpret_cast<const uint8_t *>(pixels),
        esphome::display::ColorBitness::COLOR_BITNESS_565,
        false, 0, 0, 0);
  }
};

class ClockwiseComponent : public Component {
 private:
  ClockfaceManager _manager;
  CWDateTime* _cwDateTime{nullptr};
  ESPHomeGFXWrapper* _gfxWrapper{nullptr};
   esphome::display::Display* _matrixDisplay{nullptr};
   esphome::time::RealTimeClock* _rtc{nullptr};
   std::string _notifText;
   uint32_t _notifStartMs{0};
   uint32_t _notifDurationMs{0};
   ESPPreferenceObject _facePref_;
   void renderNotification_();
   void loadSavedFace_();
   void saveActiveFace_(const char *name);

 public:
  ClockwiseComponent() = default;
  void setup() override;
  void loop() override;
  void draw();
  void dump_config() override;
  void set_matrix_display(esphome::display::Display* display) { _matrixDisplay = display; }
  void set_time(esphome::time::RealTimeClock* rtc_) { _rtc = rtc_; }
  ClockfaceManager& get_manager() { return _manager; }

  // Entity-facing wrappers — delegate to ClockfaceManager
  void set_active_face(int index);
  void set_active_face_by_name(const std::string &name);
  void set_rotation(bool enabled) { _manager.setRotation(enabled); }
  void set_rotation_interval(unsigned long ms) { _manager.setIntervalMs(ms); }
  void showNotification(const std::string &msg, uint32_t durationMs);
  void clearNotification();
  bool hasActiveNotification() const;

  // Script clockface storage helpers (littlefs partition)
  std::string write_script(const std::string &name, const std::string &content);
  std::string list_scripts();
  std::string active_scripts_info();
};

}  // namespace clockwise_component
}  // namespace esphome
