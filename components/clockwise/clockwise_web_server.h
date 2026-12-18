#pragma once

#include <cstdint>

#ifdef USE_ESP32
#include "esp_http_server.h"

namespace esphome {
namespace clockwise_component {

class ClockwiseComponent;

// Minimal ESP-IDF HTTP server for the standalone control panel. It keeps the
// footprint small: two client sockets, fixed-size stack buffers, no per-entity
// state, and static files streamed from littlefs in small chunks.
class ClockwiseWebServer {
 public:
  ClockwiseWebServer(ClockwiseComponent *parent, uint16_t port) : _parent(parent), _port(port) {}
  bool start();
  bool started() const { return _server != nullptr; }

 private:
  ClockwiseComponent *_parent;
  httpd_handle_t _server{nullptr};
  uint16_t _port{80};

  static esp_err_t indexHandler_(httpd_req_t *req);
  static esp_err_t statusHandler_(httpd_req_t *req);
  static esp_err_t facesHandler_(httpd_req_t *req);
  static esp_err_t faceHandler_(httpd_req_t *req);
  static esp_err_t brightnessHandler_(httpd_req_t *req);
  static esp_err_t rotationHandler_(httpd_req_t *req);
  static esp_err_t intervalHandler_(httpd_req_t *req);
  static esp_err_t timeFormatHandler_(httpd_req_t *req);
  static esp_err_t timezoneHandler_(httpd_req_t *req);
  static esp_err_t notificationHandler_(httpd_req_t *req);
  static esp_err_t notificationClearHandler_(httpd_req_t *req);
  static esp_err_t scriptHandler_(httpd_req_t *req);
  static esp_err_t webUiHandler_(httpd_req_t *req);
  static esp_err_t restartHandler_(httpd_req_t *req);
};

}  // namespace clockwise_component
}  // namespace esphome

#endif  // USE_ESP32
