#pragma once

#include "esphome/components/select/select.h"
#include "esphome/core/component.h"
#include "esphome/core/helpers.h"
#include "clockwise_component.h"

namespace esphome {
namespace clockwise_component {

// Select whose options are the faces registered at boot (compiled C++ faces
// plus every "*.be" script in littlefs). HA reads the option list when it
// connects, so scripts uploaded at runtime appear after a device restart.
class ClockwiseSelect : public select::Select, public PollingComponent {
 public:
  void set_clockwise(ClockwiseComponent *clockwise) { clockwise_ = clockwise; }
  void setup() override;
  void update() override;
  void dump_config() override;
  float get_setup_priority() const override { return setup_priority::LATE; }

 protected:
  void control(size_t index) override;
  void build_options_();

  ClockwiseComponent *clockwise_{nullptr};
};

}  // namespace clockwise_component
}  // namespace esphome
