#pragma once

#include "esphome/core/component.h"
#include "esphome/core/preferences.h"
#include "esphome/components/display/display.h"
#include "esphome/components/time/real_time_clock.h"
#include "CWDateTime.h"
#include "CWDateTimeESPTime.h"
#include "clockface_manager.h"
#include <Adafruit_GFX.h>
#include <atomic>
#include <cstdint>
#include <string>

namespace esphome {
namespace clockwise_component {

class ClockwiseWebServer;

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
  friend class ClockwiseWebServer;

  ClockfaceManager _manager;
  CWDateTime* _cwDateTime{nullptr};
  ESPHomeGFXWrapper* _gfxWrapper{nullptr};
  esphome::display::Display* _matrixDisplay{nullptr};
  esphome::time::RealTimeClock* _rtc{nullptr};
  std::string _notifText;
  uint32_t _notifStartMs{0};
  uint32_t _notifDurationMs{0};
  ESPPreferenceObject _facePref_;
  ESPPreferenceObject _brightnessPref_;
  ESPPreferenceObject _rotationPref_;
  ESPPreferenceObject _time24Pref_;
  ESPPreferenceObject _timezonePref_;

  esphome::time::ParsedTimezone _defaultTimezone_{};
  std::atomic<bool> _use24h_{true};
  std::atomic<int> _pendingUse24h_{-1};
  std::atomic_flag _timezoneLock_ = ATOMIC_FLAG_INIT;
  char _timezonePosix_[64]{};
  char _pendingTimezone_[64]{};
  bool _pendingTimezoneSet_{false};

  uint8_t _initialBrightness{32};
  std::atomic<uint8_t> _brightness_{32};
  std::atomic<bool> _notifActive_{false};
  bool _brightnessApplyPending_{false};
  uint16_t _webPanelPort{80};
  ClockwiseWebServer* _webServer{nullptr};
  bool _webStartAttempted_{false};
  uint32_t _lastWebStartAttemptMs_{0};

  // Main-loop command queue fed by HTTP handlers (httpd runs in its own task).
  std::atomic<int> _pendingFace_{-1};
  std::atomic<int> _pendingBrightness_{-1};
  std::atomic<int> _pendingRotation_{-1};
  std::atomic<uint32_t> _pendingIntervalMs_{0};
  std::atomic<bool> _pendingClearNotification_{false};
  std::atomic<bool> _pendingReboot_{false};
  bool _rebootScheduled_{false};
  uint32_t _rebootAtMs_{0};
  std::atomic_flag _notifLock_ = ATOMIC_FLAG_INIT;
  bool _pendingNotification_{false};
  char _pendingNotifText_[129]{};
  uint32_t _pendingNotifDurationMs_{0};

  void renderNotification_();
  void loadSavedFace_();
  void saveActiveFace_(const char *name);
  void loadSavedSettings_();
  void loadSavedTimeSettings_();
  void saveBrightness_();
  void saveRotation_();
  void saveUse24h_();
  void saveTimezone_();
  void applyBrightness_();
  void processPendingCommands_();
  void startWebPanelIfNeeded_();

  // HTTP-task entry points (validated by ClockwiseWebServer, applied in loop()).
  void requestFaceChange_(int index);
  void requestBrightnessChange_(uint8_t value);
  void requestRotationChange_(bool enabled);
  void requestIntervalChange_(uint32_t ms);
  void requestUse24hChange_(bool enabled);
  void requestTimezoneChange_(const char *posix);
  void requestNotification_(const char *msg, uint32_t durationMs);
  void requestClearNotification_();
  void requestReboot_();

 public:
  ClockwiseComponent() = default;
  void setup() override;
  void loop() override;
  void draw();
  void dump_config() override;
  void set_matrix_display(esphome::display::Display* display) { _matrixDisplay = display; }
  void set_time(esphome::time::RealTimeClock* rtc_) { _rtc = rtc_; }
  void set_initial_brightness(uint8_t value) { _initialBrightness = value; }
  void set_web_panel_port(uint16_t port) { _webPanelPort = port; }
  ClockfaceManager& get_manager() { return _manager; }

  // Entity-facing wrappers — delegate to ClockfaceManager
  void set_active_face(int index);
  void set_active_face_by_name(const std::string &name);
  void set_rotation(bool enabled);
  void set_rotation_interval(unsigned long ms);
  bool rotation_enabled() const { return _manager.rotationEnabled(); }
  unsigned long rotation_interval_ms() const { return _manager.intervalMs(); }
  void set_brightness(uint8_t value);
  uint8_t get_brightness() const { return _brightness_.load(); }
  void set_use_24h(bool enabled);
  bool get_use_24h() const { return _use24h_.load(); }
  std::string set_timezone(const char *posix);
  std::string set_timezone(const std::string &posix) { return set_timezone(posix.c_str()); }
  void get_timezone_posix(char *out, size_t out_size);
  bool notification_active() const { return _notifActive_.load(); }
  bool time_valid() const { return _rtc != nullptr && _rtc->now().is_valid(); }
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
