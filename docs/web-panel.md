# Standalone web control panel (v1)

Clockwise can be controlled from a phone browser on the local network without
Home Assistant. The ESPHome API stays enabled by default and continues to
expose the same component methods (`set_clockface`, notifications, script
upload/list), so HA and the local panel are peer front ends.

## Design

- **Server**: `components/clockwise/clockwise_web_server.{h,cpp}`, a minimal
  ESP-IDF `esp_http_server` setup owned by `ClockwiseComponent`. It does not
  use ESPHome's `web_server` component or its entity/JSON machinery.
- **Footprint**: port 80, two client sockets, a 4 KB httpd task stack, fixed
  stack buffers for query strings/JSON, and no persistent per-request state.
  The server starts early in `ClockwiseComponent::loop()` (before any Berry VM
  is active) and allocates its sockets for the current configuration
  (`CONFIG_LWIP_MAX_SOCKETS` is sized to 12 with the default YAML).
- **UI**: `web/index.html` is a single self-contained mobile-first HTML/CSS/JS
  file (no CDN, no framework). At build time it is embedded as a seed string
  in `builtin_web.cpp`; on boot it is written to littlefs at
  `/web/index.html` with true write-if-missing semantics, like the built-in
  Berry scripts (existing non-empty files are kept). The HTTP handler reads the
  file from littlefs in 256-byte chunks and streams it with chunked transfer
  encoding, so the page stays editable without touching C++ or rebuilding.
- **Command safety**: `esp_http_server` runs in its own FreeRTOS task. HTTP
  handlers never mutate face/display/notification state directly; they queue
  small commands (face index, brightness, rotation, interval, 24h/12h time
  format, timezone, notification text, clear, reboot) that
  `ClockwiseComponent::loop()` applies on the main loop. Script uploads stream
  directly to littlefs through a temp file (`<name>.be.tmp`) and rename over
  the target on success; littlefs is built with `-DLFS_THREADSAFE` and a
  recursive mutex so HTTP task file access and main-loop script loading cannot
  corrupt the filesystem.
- **Time settings**: 24h/12h is persisted in NVS and toggles
  `CWDateTimeESPTime::use24hFormat`; Berry scripts see `cw_hour()` as the
  display hour (1..12 in 12h mode) and use `cw_hour24()` for day/night or math.
  The timezone is a POSIX TZ string (e.g. `<-03>3` or
  `EST5EDT,M3.2.0,M11.1.0`) parsed on-device into ESPHome's `ParsedTimezone`
  and applied with `time::set_global_tz()`; an empty stored value means the
  YAML-configured firmware default. The panel offers common presets plus a
  custom POSIX field, and shows the live device time and current UTC offset.
- **Persistence**: active face, brightness, rotation enabled, rotation
  interval, 24h format, and timezone override are stored in ESPHome
  preferences (NVS). `initial_brightness` in `clockwise.yaml` (default 32) is
  only used on first boot before a saved brightness exists; keep it in sync
  with the display's `brightness:` value. The existing `number`/`switch`
  entities (plus the "24 Hour Time" switch and API services) read/write the
  same component state, so HA and the panel reflect each other.

## Endpoints

All responses are small JSON objects (`{"ok":true,...}` or
`{"ok":false,"error":"..."}`); mutating endpoints use `POST` and query
parameters (URL-encoded).

| Method | Path | Parameters / body | Action |
|---|---|---|---|
| `GET` | `/`, `/index.html` | — | Stream `/web/index.html` from littlefs |
| `GET` | `/api/status` | — | Active face, rotation/interval, brightness, `use24h`, `time_valid`, `local_time`, `timezone` (stored POSIX override or `""`), `utc_offset_seconds`, notification state, WiFi/IP, heap free/largest, uptime |
| `GET` | `/api/faces` | — | `{"count","active","faces":[...]}` in registration order |
| `POST` | `/api/face` | `name` | Switch active face by name (`404` if unknown); re-selecting the active face reloads its script |
| `POST` | `/api/brightness` | `value=0..255` | Set display brightness |
| `POST` | `/api/rotation` | `enabled=0\|1` | Enable/disable face rotation |
| `POST` | `/api/interval` | `seconds=10..3600` | Set rotation interval |
| `POST` | `/api/timeformat` | `use24h=0\|1` | Toggle 24h / 12h display format |
| `POST` | `/api/timezone` | `posix=<POSIX TZ>` (max 63 chars; empty or `__default__` resets to the YAML timezone) | Parse and apply timezone override |
| `POST` | `/api/notification` | `message` (max 128 bytes), `duration_s=1..300` (default 15) | Show bottom-bar notification |
| `POST` | `/api/notification/clear` | — | Clear notification |
| `POST` | `/api/script` | `name`, raw body (`.be` source, max 128 KB) | Stream-write script to littlefs atomically |
| `POST` | `/api/ui` | raw body (`web/index.html`, max 128 KB) | Stream-write `/web/index.html` to littlefs atomically (takes effect on next page load) |
| `POST` | `/api/restart` | — | Reboot after the response is sent |

Script uploads with a new filename need a reboot to appear in the face list
(the face registry is built at boot). Uploading over an existing face takes
effect when that face is selected again (tapping the active face reloads it)
or after a reboot.

Because seeding is true write-if-missing, a firmware update does not overwrite
an existing `/web/index.html` or an existing `*.be` file on littlefs. Push an
updated page without reflashing with:

```bash
curl -X POST --data-binary @web/index.html http://matrix-display.local/api/ui
```

The panel has no authentication and is intended for a trusted home LAN.

## Out of scope for v1

WiFi provisioning/captive portal from the panel, automatic LDR brightness,
boot status screens, and the missing legacy faces are independent follow-ups
and do not change this server contract.
