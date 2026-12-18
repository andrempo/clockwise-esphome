#pragma once

#include "esphome/core/defines.h"
#include "esphome/components/time/posix_tz.h"

namespace esphome {
namespace clockwise_component {

// Parse a POSIX TZ string (e.g. "<-03>3", "EST5EDT,M3.2.0,M11.1.0")
// into ESPHome's ParsedTimezone. Mirrors aioesphomeapi.posix_tz.parse_posix_tz.
bool parse_posix_tz(const char *tz_string, esphome::time::ParsedTimezone &out);

}  // namespace clockwise_component
}  // namespace esphome
