#pragma once

#include <string>
#include "IClockface.h"
#include "CWDateTime.h"

namespace esphome {
namespace clockwise_component {
class ESPHomeGFXWrapper;
}
}

// Clockface implemented by a Berry script stored on littlefs (e.g. "station.be").
// Script contract:
//   - optional `def setup() ... end` (called once when the face is activated)
//   - required `def update() ... end` (called every frame)
class ScriptClockface : public IClockface {
 public:
  ScriptClockface(const std::string &name, const std::string &filename,
                  esphome::clockwise_component::ESPHomeGFXWrapper *gfx)
      : _name(name), _filename(filename), _gfx(gfx) {}

  void setup(CWDateTime *dateTime) override;
  void update() override;

 private:
  std::string _name;
  std::string _filename;
  esphome::clockwise_component::ESPHomeGFXWrapper *_gfx;
};
