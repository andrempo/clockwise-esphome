#include "clockface_manager.h"
#ifdef ARDUINO
#include "esphome/core/log.h"
#include <Arduino.h>
#else
#ifdef ESP_PLATFORM
#include <Arduino.h>  // arduino_compat shim on esp-idf builds
#else
#include <cstdint>
static unsigned long millis() { return 0; }  // host/native stub (pre-IDF behavior)
#endif
#endif

static const char* TAG = "clockwise_manager";

void ClockfaceManager::registerFace(IClockface* face, const char* name) {
    _faces.push_back({face, std::string(name ? name : "")});
}

void ClockfaceManager::setActive(int index) {
    if (index < 0 || index >= count()) return;
    _activeIndex = index;
    _faceNeedsSetup = true;
}

int ClockfaceManager::indexOf(const std::string& name) const {
    for (int i = 0; i < count(); i++) {
        if (_faces[i].name == name) return i;
    }
    return -1;
}

void ClockfaceManager::setActiveByName(const std::string& name) {
    int idx = indexOf(name);
    if (idx >= 0) setActive(idx);
}

const char* ClockfaceManager::nameAt(int index) const {
    if (index < 0 || index >= count()) return "";
    return _faces[index].name.c_str();
}

void ClockfaceManager::setRotation(bool enabled) {
    _rotationEnabled = enabled;
    _lastSwitchMs = millis();
}

void ClockfaceManager::setIntervalMs(unsigned long ms) {
    _intervalMs = ms;
}

const char* ClockfaceManager::activeName() const {
    if (_faces.empty()) return "";
    return _faces[_activeIndex].name.c_str();
}

bool ClockfaceManager::activeNeedsDoubleBuffer() const {
  if (_faces.empty()) return false;
  if (_activeIndex < 0 || _activeIndex >= (int)_faces.size()) return false;
  auto* f = _faces[_activeIndex].face;
  return f ? f->needsDoubleBuffer() : false;
}

void ClockfaceManager::init(CWDateTime* dateTime) {
    _dateTime = dateTime;
    _lastSwitchMs = millis();
}

void ClockfaceManager::update() {
    if (_faces.empty()) return;

    // Rotation: cycle to next face when interval elapses
    if (_rotationEnabled && _faces.size() > 1) {
        unsigned long now = millis();
        if (now - _lastSwitchMs >= _intervalMs) {
            _activeIndex = (_activeIndex + 1) % _faces.size();
            _lastSwitchMs = now;
            _faceNeedsSetup = true;
        }
    }

     // Call setup() on first run or after switch
     if (_faceNeedsSetup) {
         _faces[_activeIndex].face->setup(_dateTime);
         _faceNeedsSetup = false;
     }

     // Reseed back buffer for incremental faces (no-op for full-redraw faces)
     _faces[_activeIndex].face->beginFrame();
     _faces[_activeIndex].face->update();
}
