#include "clockwise_web_server.h"

#ifdef USE_ESP32

#include "clockwise_component.h"
#include "posix_tz_parse.h"
#include "script_storage.h"

#include "esphome/core/log.h"
#include "esphome/components/network/util.h"

#include "esp_heap_caps.h"
#include "esp_http_server.h"
#include <Arduino.h>
#include <cctype>
#include <cerrno>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <strings.h>
#include <sys/socket.h>
#include <unistd.h>

namespace esphome {
namespace clockwise_component {

static const char *TAG = "clockwise.web";

namespace {

static constexpr size_t QUERY_BUF_SIZE = 512;
// URL-encoded 128-byte max notification message (worst case 3x) still fits.
static constexpr size_t PARAM_BUF_SIZE = 400;
static constexpr size_t MAX_SCRIPT_UPLOAD = 128 * 1024;
static constexpr size_t MAX_WEB_UI_UPLOAD = 128 * 1024;

enum class UploadResult : uint8_t { OK, RECV_ERROR, WRITE_ERROR, FINALIZE_ERROR };

void safeClose(httpd_handle_t hd, int sockfd) {
  (void) hd;
  // Shut down receive before close to avoid lwIP TCP teardown races.
  shutdown(sockfd, SHUT_RD);
  close(sockfd);
}

esp_err_t sendJson(httpd_req_t *req, const char *body) {
  httpd_resp_set_type(req, "application/json");
  httpd_resp_set_hdr(req, "Cache-Control", "no-store");
  return httpd_resp_send(req, body, strlen(body));
}

size_t jsonEscapeChar(unsigned char c, char out[6]) {
  switch (c) {
    case '"':
      out[0] = '\\';
      out[1] = '"';
      return 2;
    case '\\':
      out[0] = '\\';
      out[1] = '\\';
      return 2;
    case '\n':
      out[0] = '\\';
      out[1] = 'n';
      return 2;
    case '\r':
      out[0] = '\\';
      out[1] = 'r';
      return 2;
    case '\t':
      out[0] = '\\';
      out[1] = 't';
      return 2;
    default:
      if (c < 0x20) {
        out[0] = '\\';
        out[1] = 'u';
        out[2] = '0';
        out[3] = '0';
        out[4] = (char) ("0123456789abcdef"[c >> 4]);
        out[5] = (char) ("0123456789abcdef"[c & 0x0F]);
        return 6;
      }
      out[0] = (char) c;
      return 1;
  }
}

bool escapeJsonString(const char *src, char *dst, size_t dst_size) {
  if (!src)
    src = "";
  size_t pos = 0;
  for (const unsigned char *p = (const unsigned char *) src; *p; ++p) {
    char piece[6];
    size_t len = jsonEscapeChar(*p, piece);
    if (pos + len >= dst_size)
      return false;
    memcpy(dst + pos, piece, len);
    pos += len;
  }
  if (dst_size == 0)
    return false;
  dst[pos] = '\0';
  return true;
}

esp_err_t sendError(httpd_req_t *req, const char *status, const char *message) {
  char escaped[128];
  if (!escapeJsonString(message, escaped, sizeof(escaped)))
    snprintf(escaped, sizeof(escaped), "error");
  char body[192];
  snprintf(body, sizeof(body), "{\"ok\":false,\"error\":\"%s\"}", escaped);
  httpd_resp_set_status(req, status);
  return sendJson(req, body);
}

bool sendChunkLiteral(httpd_req_t *req, const char *text) {
  return httpd_resp_send_chunk(req, text, strlen(text)) == ESP_OK;
}

bool sendEscapedChunk(httpd_req_t *req, const char *text) {
  if (!text)
    text = "";
  char out[96];
  size_t pos = 0;
  for (const unsigned char *p = (const unsigned char *) text; *p; ++p) {
    char piece[6];
    size_t len = jsonEscapeChar(*p, piece);
    if (pos + len > sizeof(out)) {
      if (httpd_resp_send_chunk(req, out, pos) != ESP_OK)
        return false;
      pos = 0;
    }
    memcpy(out + pos, piece, len);
    pos += len;
  }
  if (pos && httpd_resp_send_chunk(req, out, pos) != ESP_OK)
    return false;
  return true;
}

void urlDecode(char *str) {
  char *write = str;
  for (char *read = str; *read; ++read) {
    if (*read == '%' && read[1] && read[2] && isxdigit((unsigned char) read[1]) &&
        isxdigit((unsigned char) read[2])) {
      char hex[3] = {read[1], read[2], '\0'};
      *write++ = (char) strtol(hex, nullptr, 16);
      read += 2;
    } else if (*read == '+') {
      *write++ = ' ';
    } else {
      *write++ = *read;
    }
  }
  *write = '\0';
}

bool getQueryParam(httpd_req_t *req, const char *key, char *out, size_t out_size) {
  size_t query_len = httpd_req_get_url_query_len(req);
  if (query_len == 0 || query_len >= QUERY_BUF_SIZE)
    return false;
  char query[QUERY_BUF_SIZE];
  if (httpd_req_get_url_query_str(req, query, sizeof(query)) != ESP_OK)
    return false;
  if (httpd_query_key_value(query, key, out, out_size) != ESP_OK)
    return false;
  urlDecode(out);
  return true;
}

bool parseInt(const char *text, long min_value, long max_value, long &out) {
  if (!text || !text[0])
    return false;
  errno = 0;
  char *end = nullptr;
  long value = strtol(text, &end, 10);
  if (errno != 0 || end == text || *end != '\0' || value < min_value || value > max_value)
    return false;
  out = value;
  return true;
}

bool parseBool(const char *text, bool &out) {
  if (!text || !text[0])
    return false;
  if (strcasecmp(text, "1") == 0 || strcasecmp(text, "true") == 0 || strcasecmp(text, "on") == 0) {
    out = true;
    return true;
  }
  if (strcasecmp(text, "0") == 0 || strcasecmp(text, "false") == 0 || strcasecmp(text, "off") == 0) {
    out = false;
    return true;
  }
  return false;
}

UploadResult receiveBodyToWriter(httpd_req_t *req, ScriptStorage *storage, ScriptWriter &writer) {
  char buffer[512];
  size_t remaining = req->content_len;
  int timeouts = 0;
  while (remaining > 0) {
    size_t want = remaining < sizeof(buffer) ? remaining : sizeof(buffer);
    int received = httpd_req_recv(req, buffer, want);
    if (received == HTTPD_SOCK_ERR_TIMEOUT) {
      if (++timeouts > 3)
        return UploadResult::RECV_ERROR;
      continue;
    }
    if (received <= 0)
      return UploadResult::RECV_ERROR;
    timeouts = 0;
    if (!storage->writeScriptChunk(writer, buffer, (size_t) received))
      return UploadResult::WRITE_ERROR;
    remaining -= (size_t) received;
  }
  return storage->finishScriptWriter(writer) ? UploadResult::OK : UploadResult::FINALIZE_ERROR;
}

}  // namespace

bool ClockwiseWebServer::start() {
  if (_server)
    return true;

  httpd_config_t config = HTTPD_DEFAULT_CONFIG();
  config.server_port = _port;
  config.max_open_sockets = 2;
  config.backlog_conn = 2;
  config.max_uri_handlers = 16;
  // Keep the handler stack lean: fixed stack buffers + 4 KB task stack. Starting
  // the server early in loop() allocates it before any Berry VM becomes active.
  config.stack_size = 4096;
  config.lru_purge_enable = true;
  config.close_fn = safeClose;

  esp_err_t err = httpd_start(&_server, &config);
  if (err != ESP_OK) {
    _server = nullptr;
    ESP_LOGW(TAG, "HTTP panel start failed on port %u (%s)", (unsigned) _port, esp_err_to_name(err));
    return false;
  }

  auto reg = [this](const char *uri, httpd_method_t method, esp_err_t (*handler)(httpd_req_t *)) {
    httpd_uri_t entry{};
    entry.uri = uri;
    entry.method = method;
    entry.handler = handler;
    entry.user_ctx = this;
    esp_err_t reg_err = httpd_register_uri_handler(_server, &entry);
    if (reg_err != ESP_OK)
      ESP_LOGE(TAG, "Handler registration failed for %s (%s)", uri, esp_err_to_name(reg_err));
  };

  reg("/", HTTP_GET, indexHandler_);
  reg("/index.html", HTTP_GET, indexHandler_);
  reg("/api/status", HTTP_GET, statusHandler_);
  reg("/api/faces", HTTP_GET, facesHandler_);
  reg("/api/face", HTTP_POST, faceHandler_);
  reg("/api/brightness", HTTP_POST, brightnessHandler_);
  reg("/api/rotation", HTTP_POST, rotationHandler_);
  reg("/api/interval", HTTP_POST, intervalHandler_);
  reg("/api/timeformat", HTTP_POST, timeFormatHandler_);
  reg("/api/timezone", HTTP_POST, timezoneHandler_);
  reg("/api/notification", HTTP_POST, notificationHandler_);
  reg("/api/notification/clear", HTTP_POST, notificationClearHandler_);
  reg("/api/script", HTTP_POST, scriptHandler_);
  reg("/api/ui", HTTP_POST, webUiHandler_);
  reg("/api/restart", HTTP_POST, restartHandler_);

  ESP_LOGI(TAG, "HTTP panel listening on port %u (2 client sockets)", (unsigned) _port);
  return true;
}

esp_err_t ClockwiseWebServer::indexHandler_(httpd_req_t *req) {
  auto *storage = &ScriptStorage::instance();
  ScriptReader reader;
  if (!storage->openFileReader("/web/index.html", reader))
    return sendError(req, "500 Internal Server Error", "web UI missing in littlefs");

  httpd_resp_set_type(req, "text/html; charset=utf-8");
  httpd_resp_set_hdr(req, "Cache-Control", "no-store");

  esp_err_t result = ESP_OK;
  size_t size = 0;
  while (true) {
    const char *chunk = storage->readScriptChunk(reader, &size);
    if (!chunk || size == 0)
      break;
    if (httpd_resp_send_chunk(req, chunk, size) != ESP_OK) {
      result = ESP_FAIL;
      break;
    }
  }
  storage->closeScriptReader(reader);
  if (result == ESP_OK && httpd_resp_send_chunk(req, nullptr, 0) != ESP_OK)
    result = ESP_FAIL;
  return result;
}

esp_err_t ClockwiseWebServer::statusHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  auto &cw = *self->_parent;
  auto &mgr = cw.get_manager();

  char face[96];
  if (!escapeJsonString(mgr.activeName(), face, sizeof(face)))
    snprintf(face, sizeof(face), "?");

  esphome::ESPTime now = cw._rtc ? cw._rtc->now() : esphome::ESPTime{};
  bool time_valid = now.is_valid();
  char local_time[12] = "--:--:--";
  if (time_valid)
    snprintf(local_time, sizeof(local_time), "%02d:%02d:%02d", now.hour, now.minute, now.second);

  char tz[64];
  cw.get_timezone_posix(tz, sizeof(tz));
  char tz_json[96];
  if (!escapeJsonString(tz, tz_json, sizeof(tz_json)))
    snprintf(tz_json, sizeof(tz_json), "?");

  char ip[network::IP_ADDRESS_BUFFER_SIZE] = "";
  auto ips = network::get_ip_addresses();
  for (const auto &addr : ips) {
    if (addr.is_set()) {
      addr.str_to(ip);
      break;
    }
  }
  bool wifi_connected = network::is_connected();

  char body[960];
  snprintf(body, sizeof(body),
           "{\"ok\":true,\"face\":\"%s\",\"face_index\":%d,\"face_count\":%d,"
           "\"rotation\":%s,\"interval_ms\":%lu,\"brightness\":%u,"
           "\"use24h\":%s,\"time_valid\":%s,\"local_time\":\"%s\","
           "\"timezone\":\"%s\",\"utc_offset_seconds\":%ld,"
           "\"notif_active\":%s,\"wifi_connected\":%s,\"ip\":\"%s\","
           "\"heap_free\":%lu,\"heap_largest\":%lu,\"uptime_s\":%lu}",
           face, mgr.activeIndex(), mgr.count(), mgr.rotationEnabled() ? "true" : "false",
           (unsigned long) mgr.intervalMs(), (unsigned) cw.get_brightness(),
           cw.get_use_24h() ? "true" : "false", time_valid ? "true" : "false", local_time, tz_json,
           (long) esphome::ESPTime::timezone_offset(), cw.notification_active() ? "true" : "false",
           wifi_connected ? "true" : "false", ip,
           (unsigned long) heap_caps_get_free_size(MALLOC_CAP_8BIT),
           (unsigned long) heap_caps_get_largest_free_block(MALLOC_CAP_8BIT),
           (unsigned long) (millis() / 1000));
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::facesHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  auto &mgr = self->_parent->get_manager();

  httpd_resp_set_type(req, "application/json");
  httpd_resp_set_hdr(req, "Cache-Control", "no-store");

  char head[64];
  snprintf(head, sizeof(head), "{\"count\":%d,\"active\":\"", mgr.count());
  if (!sendChunkLiteral(req, head))
    return ESP_FAIL;
  if (!sendEscapedChunk(req, mgr.activeName()))
    return ESP_FAIL;
  if (!sendChunkLiteral(req, "\",\"faces\":["))
    return ESP_FAIL;
  for (int i = 0; i < mgr.count(); ++i) {
    if (i > 0 && !sendChunkLiteral(req, ","))
      return ESP_FAIL;
    if (!sendChunkLiteral(req, "\"") || !sendEscapedChunk(req, mgr.nameAt(i)) ||
        !sendChunkLiteral(req, "\""))
      return ESP_FAIL;
  }
  if (!sendChunkLiteral(req, "]}"))
    return ESP_FAIL;
  return httpd_resp_send_chunk(req, nullptr, 0) == ESP_OK ? ESP_OK : ESP_FAIL;
}

esp_err_t ClockwiseWebServer::faceHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  auto &mgr = self->_parent->get_manager();
  char value[PARAM_BUF_SIZE];
  if (!getQueryParam(req, "name", value, sizeof(value)) || !value[0])
    return sendError(req, "400 Bad Request", "missing name");

  int index = -1;
  for (int i = 0; i < mgr.count(); ++i) {
    if (strcmp(mgr.nameAt(i), value) == 0) {
      index = i;
      break;
    }
  }
  if (index < 0)
    return sendError(req, "404 Not Found", "unknown face");

  self->_parent->requestFaceChange_(index);

  char face[160];
  if (!escapeJsonString(value, face, sizeof(face)))
    snprintf(face, sizeof(face), "?");
  char body[224];
  snprintf(body, sizeof(body), "{\"ok\":true,\"face\":\"%s\",\"index\":%d}", face, index);
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::brightnessHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  char value[PARAM_BUF_SIZE];
  long brightness = 0;
  if (!getQueryParam(req, "value", value, sizeof(value)) ||
      !parseInt(value, 0, 255, brightness))
    return sendError(req, "400 Bad Request", "brightness must be 0..255");

  self->_parent->requestBrightnessChange_((uint8_t) brightness);
  char body[64];
  snprintf(body, sizeof(body), "{\"ok\":true,\"brightness\":%ld}", brightness);
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::rotationHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  char value[PARAM_BUF_SIZE];
  bool enabled = false;
  if (!getQueryParam(req, "enabled", value, sizeof(value)) || !parseBool(value, enabled))
    return sendError(req, "400 Bad Request", "enabled must be 0 or 1");

  self->_parent->requestRotationChange_(enabled);
  return sendJson(req, enabled ? "{\"ok\":true,\"rotation\":true}"
                               : "{\"ok\":true,\"rotation\":false}");
}

esp_err_t ClockwiseWebServer::intervalHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  char value[PARAM_BUF_SIZE];
  long seconds = 0;
  if (!getQueryParam(req, "seconds", value, sizeof(value)) ||
      !parseInt(value, 10, 3600, seconds))
    return sendError(req, "400 Bad Request", "seconds must be 10..3600");

  self->_parent->requestIntervalChange_((uint32_t) seconds * 1000UL);
  char body[64];
  snprintf(body, sizeof(body), "{\"ok\":true,\"interval_ms\":%lu}",
           (unsigned long) seconds * 1000UL);
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::timeFormatHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  char value[PARAM_BUF_SIZE];
  bool enabled = false;
  if (!getQueryParam(req, "use24h", value, sizeof(value)) || !parseBool(value, enabled))
    return sendError(req, "400 Bad Request", "use24h must be 0 or 1");

  self->_parent->requestUse24hChange_(enabled);
  return sendJson(req, enabled ? "{\"ok\":true,\"use24h\":true}"
                               : "{\"ok\":true,\"use24h\":false}");
}

esp_err_t ClockwiseWebServer::timezoneHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  char value[PARAM_BUF_SIZE];
  if (!getQueryParam(req, "posix", value, sizeof(value)))
    return sendError(req, "400 Bad Request", "missing posix timezone");

  bool reset = value[0] == '\0' || strcmp(value, "__default__") == 0;
  if (!reset) {
    if (strlen(value) >= 64)
      return sendError(req, "400 Bad Request", "timezone string too long (max 63 chars)");
    esphome::time::ParsedTimezone parsed{};
    if (!parse_posix_tz(value, parsed))
      return sendError(req, "400 Bad Request", "invalid POSIX timezone");
  }

  self->_parent->requestTimezoneChange_(reset ? "" : value);
  char escaped[96];
  if (reset)
    escaped[0] = '\0';
  else if (!escapeJsonString(value, escaped, sizeof(escaped)))
    snprintf(escaped, sizeof(escaped), "?");
  char body[192];
  snprintf(body, sizeof(body), "{\"ok\":true,\"timezone\":\"%s\"}", escaped);
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::notificationHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  char message[PARAM_BUF_SIZE];
  if (!getQueryParam(req, "message", message, sizeof(message)) || !message[0])
    return sendError(req, "400 Bad Request", "missing message");
  if (strlen(message) > 128)
    return sendError(req, "400 Bad Request", "message too long");

  long duration = 15;
  char duration_text[16];
  if (getQueryParam(req, "duration_s", duration_text, sizeof(duration_text))) {
    if (!parseInt(duration_text, 1, 300, duration))
      return sendError(req, "400 Bad Request", "duration_s must be 1..300");
  }

  self->_parent->requestNotification_(message, (uint32_t) duration * 1000UL);
  return sendJson(req, "{\"ok\":true,\"queued\":true}");
}

esp_err_t ClockwiseWebServer::notificationClearHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  self->_parent->requestClearNotification_();
  return sendJson(req, "{\"ok\":true,\"cleared\":true}");
}

esp_err_t ClockwiseWebServer::scriptHandler_(httpd_req_t *req) {
  auto *storage = &ScriptStorage::instance();
  if (!storage->mounted() && !storage->init())
    return sendError(req, "500 Internal Server Error", "littlefs not mounted");

  char name[PARAM_BUF_SIZE];
  if (!getQueryParam(req, "name", name, sizeof(name)) || !name[0])
    return sendError(req, "400 Bad Request", "missing name");
  std::string filename = ScriptStorage::normalizeFilename(name);
  if (filename.empty())
    return sendError(req, "400 Bad Request", "invalid name (use letters, digits, '_' or '-')");

  if (req->content_len == 0)
    return sendError(req, "400 Bad Request", "empty script");
  if (req->content_len > MAX_SCRIPT_UPLOAD)
    return sendError(req, "413 Payload Too Large", "script larger than 128 KB");

  ScriptWriter writer;
  if (!storage->openScriptWriter(filename, writer))
    return sendError(req, "500 Internal Server Error", "failed to open script");

  UploadResult upload = receiveBodyToWriter(req, storage, writer);
  if (upload != UploadResult::OK) {
    storage->abortScriptWriter(writer);
    if (upload == UploadResult::WRITE_ERROR)
      return sendError(req, "500 Internal Server Error", "failed to write script");
    if (upload == UploadResult::FINALIZE_ERROR)
      return sendError(req, "500 Internal Server Error", "failed to finalize script");
    return ESP_FAIL;
  }

  char body[192];
  snprintf(body, sizeof(body),
           "{\"ok\":true,\"name\":\"%s\",\"bytes\":%u,\"reboot_required\":true}",
           filename.c_str(), (unsigned) writer.bytes);
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::webUiHandler_(httpd_req_t *req) {
  auto *storage = &ScriptStorage::instance();
  if (!storage->mounted() && !storage->init())
    return sendError(req, "500 Internal Server Error", "littlefs not mounted");
  if (req->content_len == 0)
    return sendError(req, "400 Bad Request", "empty UI file");
  if (req->content_len > MAX_WEB_UI_UPLOAD)
    return sendError(req, "413 Payload Too Large", "UI file larger than 128 KB");

  ScriptWriter writer;
  if (!storage->openScriptWriter("web/index.html", writer))
    return sendError(req, "500 Internal Server Error", "failed to open web UI");
  UploadResult upload = receiveBodyToWriter(req, storage, writer);
  if (upload != UploadResult::OK) {
    storage->abortScriptWriter(writer);
    if (upload == UploadResult::WRITE_ERROR)
      return sendError(req, "500 Internal Server Error", "failed to write web UI");
    if (upload == UploadResult::FINALIZE_ERROR)
      return sendError(req, "500 Internal Server Error", "failed to finalize web UI");
    return ESP_FAIL;
  }

  char body[96];
  snprintf(body, sizeof(body), "{\"ok\":true,\"bytes\":%u}", (unsigned) writer.bytes);
  return sendJson(req, body);
}

esp_err_t ClockwiseWebServer::restartHandler_(httpd_req_t *req) {
  auto *self = static_cast<ClockwiseWebServer *>(req->user_ctx);
  self->_parent->requestReboot_();
  return sendJson(req, "{\"ok\":true,\"restarting\":true}");
}

}  // namespace clockwise_component
}  // namespace esphome

#endif  // USE_ESP32
