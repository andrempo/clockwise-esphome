#include "posix_tz_parse.h"

#include "esphome/core/log.h"

#include <cstring>

namespace esphome {
namespace clockwise_component {

namespace {

bool is_alpha(char c) { return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z'); }
bool is_digit(char c) { return c >= '0' && c <= '9'; }

bool skip_tz_name(const char *s, size_t len, size_t &pos) {
  if (pos >= len)
    return false;
  if (s[pos] == '<') {
    pos++;
    while (pos < len && s[pos] != '>')
      pos++;
    if (pos >= len)
      return false;
    pos++;
    return true;
  }
  size_t start = pos;
  while (pos < len && is_alpha(s[pos]))
    pos++;
  return pos - start >= 3;
}

bool parse_uint(const char *s, size_t len, size_t &pos, int &out) {
  size_t start = pos;
  int value = 0;
  while (pos < len && is_digit(s[pos])) {
    if (value > 1000000)
      return false;
    value = value * 10 + (s[pos] - '0');
    pos++;
  }
  if (pos == start)
    return false;
  out = value;
  return true;
}

bool parse_offset(const char *s, size_t len, size_t &pos, int32_t &out) {
  int sign = 1;
  if (pos < len && s[pos] == '-') {
    sign = -1;
    pos++;
  } else if (pos < len && s[pos] == '+') {
    pos++;
  }
  int hours = 0;
  int minutes = 0;
  int seconds = 0;
  if (!parse_uint(s, len, pos, hours))
    return false;
  if (pos < len && s[pos] == ':') {
    pos++;
    if (!parse_uint(s, len, pos, minutes))
      return false;
    if (pos < len && s[pos] == ':') {
      pos++;
      if (!parse_uint(s, len, pos, seconds))
        return false;
    }
  }
  out = (int32_t) sign * (hours * 3600 + minutes * 60 + seconds);
  return true;
}

bool parse_dst_rule_m(const char *s, size_t len, size_t &pos, esphome::time::DSTRule &rule) {
  rule.type = esphome::time::DSTRuleType::MONTH_WEEK_DAY;
  pos++;
  int value = 0;
  if (!parse_uint(s, len, pos, value) || value < 1 || value > 12)
    return false;
  rule.month = (uint8_t) value;
  if (pos >= len || s[pos] != '.')
    return false;
  pos++;
  if (!parse_uint(s, len, pos, value) || value < 1 || value > 5)
    return false;
  rule.week = (uint8_t) value;
  if (pos >= len || s[pos] != '.')
    return false;
  pos++;
  if (!parse_uint(s, len, pos, value) || value > 6)
    return false;
  rule.day_of_week = (uint8_t) value;
  return true;
}

bool parse_dst_rule_j(const char *s, size_t len, size_t &pos, esphome::time::DSTRule &rule) {
  rule.type = esphome::time::DSTRuleType::JULIAN_NO_LEAP;
  pos++;
  int value = 0;
  if (!parse_uint(s, len, pos, value) || value < 1 || value > 365)
    return false;
  rule.day = (uint16_t) value;
  return true;
}

bool parse_dst_rule_n(const char *s, size_t len, size_t &pos, esphome::time::DSTRule &rule) {
  rule.type = esphome::time::DSTRuleType::DAY_OF_YEAR;
  int value = 0;
  if (!parse_uint(s, len, pos, value) || value > 365)
    return false;
  rule.day = (uint16_t) value;
  return true;
}

bool parse_dst_rule(const char *s, size_t len, size_t &pos, esphome::time::DSTRule &rule) {
  if (pos >= len)
    return false;
  if (s[pos] == 'M' || s[pos] == 'm') {
    if (!parse_dst_rule_m(s, len, pos, rule))
      return false;
  } else if (s[pos] == 'J' || s[pos] == 'j') {
    if (!parse_dst_rule_j(s, len, pos, rule))
      return false;
  } else if (is_digit(s[pos])) {
    if (!parse_dst_rule_n(s, len, pos, rule))
      return false;
  } else {
    return false;
  }

  rule.time_seconds = 2 * 3600;
  if (pos < len && s[pos] == '/') {
    pos++;
    if (!parse_offset(s, len, pos, rule.time_seconds))
      return false;
  }
  return true;
}

}  // namespace

bool parse_posix_tz(const char *tz_string, esphome::time::ParsedTimezone &out) {
  out = esphome::time::ParsedTimezone{};
  if (!tz_string || !tz_string[0])
    return false;
  const size_t len = strlen(tz_string);
  size_t pos = 0;

  if (!skip_tz_name(tz_string, len, pos))
    return false;
  if (pos >= len || (!is_digit(tz_string[pos]) && tz_string[pos] != '+' && tz_string[pos] != '-'))
    return false;
  if (!parse_offset(tz_string, len, pos, out.std_offset_seconds))
    return false;

  if (pos >= len)
    return true;
  if (tz_string[pos] == ',')
    return false;
  if (!is_alpha(tz_string[pos]) && tz_string[pos] != '<')
    return true;

  if (!skip_tz_name(tz_string, len, pos))
    return false;

  if (pos < len && tz_string[pos] != ',' &&
      (is_digit(tz_string[pos]) || tz_string[pos] == '+' || tz_string[pos] == '-')) {
    if (!parse_offset(tz_string, len, pos, out.dst_offset_seconds))
      return false;
  } else {
    out.dst_offset_seconds = out.std_offset_seconds - 3600;
  }

  if (pos >= len || tz_string[pos] != ',')
    return true;

  pos++;
  if (!parse_dst_rule(tz_string, len, pos, out.dst_start))
    return false;
  if (pos >= len || tz_string[pos] != ',')
    return false;
  pos++;
  if (!parse_dst_rule(tz_string, len, pos, out.dst_end))
    return false;
  return pos == len;
}

}  // namespace clockwise_component
}  // namespace esphome
