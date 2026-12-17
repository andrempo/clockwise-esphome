#include "clockwise_select.h"
#include "esphome/core/log.h"
#include <cstring>

namespace esphome {
namespace clockwise_component {

static const char *const TAG = "clockwise.select";

void ClockwiseSelect::build_options_() {
  auto &mgr = clockwise_->get_manager();
  FixedVector<const char *> options;
  options.init(mgr.count());
  for (int i = 0; i < mgr.count(); i++) {
    const char *name = mgr.nameAt(i);
    if (!name || !name[0])
      continue;
    bool duplicate = false;
    for (const char *existing : options) {
      if (strcmp(existing, name) == 0) {
        duplicate = true;
        break;
      }
    }
    if (!duplicate)
      options.push_back(name);
  }
  this->traits.set_options(options);
  ESP_LOGI(TAG, "Built option list with %u face(s)", (unsigned) options.size());
}

void ClockwiseSelect::setup() { this->build_options_(); }

void ClockwiseSelect::update() {
  if (clockwise_ == nullptr)
    return;
  const char *active = clockwise_->get_manager().activeName();
  if (!active || !active[0])
    return;
  if (this->has_state() && strcmp(this->current_option().c_str(), active) == 0)
    return;
  this->publish_state(active);
}

void ClockwiseSelect::control(size_t index) {
  const char *name = this->option_at(index);
  ESP_LOGD(TAG, "Setting active face to '%s'", name);
  clockwise_->set_active_face_by_name(name);
  this->publish_state(index);
}

void ClockwiseSelect::dump_config() {
  LOG_SELECT("", "Clockwise Select", this);
  LOG_UPDATE_INTERVAL(this);
}

}  // namespace clockwise_component
}  // namespace esphome
