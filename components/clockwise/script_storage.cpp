#include "script_storage.h"

#include "esphome/core/log.h"
#include "esp_partition.h"
#include "lfs.h"
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"

#include <algorithm>
#include <cstdio>
#include <cstring>
#include <new>

static const char *TAG = "clockwise.storage";
static const char *PARTITION_LABEL = "scripts";
static const size_t BLOCK_SIZE = 4096;
static const size_t MAX_SCRIPT_BASENAME = 48;

namespace {

#ifdef LFS_THREADSAFE
SemaphoreHandle_t g_lfs_mutex = nullptr;

int lfs_lock_cb(const struct lfs_config *c) {
  (void) c;
  if (!g_lfs_mutex)
    return 0;
  return xSemaphoreTakeRecursive(g_lfs_mutex, portMAX_DELAY) == pdTRUE ? 0 : -1;
}

int lfs_unlock_cb(const struct lfs_config *c) {
  (void) c;
  if (g_lfs_mutex)
    xSemaphoreGiveRecursive(g_lfs_mutex);
  return 0;
}
#endif
int lfs_read_cb(const struct lfs_config *c, lfs_block_t block, lfs_off_t off, void *buffer, lfs_size_t size) {
  auto *part = static_cast<const esp_partition_t *>(c->context);
  esp_err_t err = esp_partition_read(part, block * c->block_size + off, buffer, size);
  return err == ESP_OK ? 0 : -1;
}

int lfs_prog_cb(const struct lfs_config *c, lfs_block_t block, lfs_off_t off, const void *buffer, lfs_size_t size) {
  auto *part = static_cast<const esp_partition_t *>(c->context);
  esp_err_t err = esp_partition_write(part, block * c->block_size + off, buffer, size);
  return err == ESP_OK ? 0 : -1;
}

int lfs_erase_cb(const struct lfs_config *c, lfs_block_t block) {
  auto *part = static_cast<const esp_partition_t *>(c->context);
  esp_err_t err = esp_partition_erase_range(part, block * c->block_size, c->block_size);
  return err == ESP_OK ? 0 : -1;
}

int lfs_sync_cb(const struct lfs_config *c) {
  (void) c;
  return 0;
}

bool endsWith(const std::string &s, const std::string &suffix) {
  return s.size() >= suffix.size() && s.compare(s.size() - suffix.size(), suffix.size(), suffix) == 0;
}
}  // namespace

ScriptStorage &ScriptStorage::instance() {
  static ScriptStorage storage;
  return storage;
}

std::string ScriptStorage::normalizeFilename(const std::string &name) {
  if (name.empty())
    return "";
  std::string base = name;
  if (endsWith(base, ".be"))
    base = base.substr(0, base.size() - 3);
  if (base.empty() || base.size() > MAX_SCRIPT_BASENAME)
    return "";
  for (char c : base) {
    bool ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '-';
    if (!ok)
      return "";
  }
  return base + ".be";
}

bool ScriptStorage::init() {
  if (_mounted)
    return true;

  _partition = esp_partition_find_first(ESP_PARTITION_TYPE_DATA, ESP_PARTITION_SUBTYPE_DATA_SPIFFS, PARTITION_LABEL);
  if (_partition == nullptr) {
    ESP_LOGE(TAG, "Partition '%s' not found (check partitions.csv)", PARTITION_LABEL);
    return false;
  }

  _cfg = new lfs_config();
  memset(_cfg, 0, sizeof(lfs_config));
  _cfg->context = const_cast<esp_partition_t *>(_partition);
  _cfg->read = lfs_read_cb;
  _cfg->prog = lfs_prog_cb;
  _cfg->erase = lfs_erase_cb;
  _cfg->sync = lfs_sync_cb;
#ifdef LFS_THREADSAFE
  if (!g_lfs_mutex)
    g_lfs_mutex = xSemaphoreCreateRecursiveMutex();
  _cfg->lock = lfs_lock_cb;
  _cfg->unlock = lfs_unlock_cb;
#endif
  _cfg->read_size = 128;
  _cfg->prog_size = 128;
  _cfg->block_size = BLOCK_SIZE;
  _cfg->block_count = _partition->size / BLOCK_SIZE;
  _cfg->cache_size = 256;
  _cfg->lookahead_size = 32;
  _cfg->block_cycles = 500;

  _lfs = new lfs_t();
  if (lfs_mount(_lfs, _cfg) != 0) {
    ESP_LOGW(TAG, "littlefs mount failed, formatting (first boot?)");
    if (lfs_format(_lfs, _cfg) != 0 || lfs_mount(_lfs, _cfg) != 0) {
      ESP_LOGE(TAG, "littlefs format/mount failed");
      return false;
    }
  }
  _mounted = true;
  ESP_LOGI(TAG, "littlefs mounted (%u bytes, %u blocks)", (unsigned) _partition->size,
           (unsigned) _cfg->block_count);
  return true;
}

std::vector<std::string> ScriptStorage::listScripts() {
  std::vector<std::string> out;
  if (!_mounted)
    return out;
  lfs_dir_t dir;
  if (lfs_dir_open(_lfs, &dir, "/") != 0)
    return out;
  lfs_info info;
  while (lfs_dir_read(_lfs, &dir, &info) > 0) {
    if (info.type == LFS_TYPE_REG) {
      std::string name(info.name);
      if (endsWith(name, ".be"))
        out.push_back(name);
    }
  }
  lfs_dir_close(_lfs, &dir);
  std::sort(out.begin(), out.end());
  return out;
}

bool ScriptStorage::exists(const std::string &filename) {
  if (!_mounted)
    return false;
  lfs_info info;
  std::string path = "/" + filename;
  return lfs_stat(_lfs, path.c_str(), &info) == 0;
}

bool ScriptStorage::readScript(const std::string &filename, std::string &out) {
  if (!_mounted)
    return false;
  lfs_file_t file;
  std::string path = "/" + filename;
  if (lfs_file_open(_lfs, &file, path.c_str(), LFS_O_RDONLY) != 0) {
    ESP_LOGE(TAG, "Failed to open script '%s'", path.c_str());
    return false;
  }
  lfs_soff_t size = lfs_file_size(_lfs, &file);
  if (size < 0) {
    lfs_file_close(_lfs, &file);
    return false;
  }
  out.resize((size_t) size);
  lfs_ssize_t read = lfs_file_read(_lfs, &file, out.data(), (lfs_size_t) size);
  lfs_file_close(_lfs, &file);
  if (read != size) {
    ESP_LOGE(TAG, "Short read for script '%s'", path.c_str());
    return false;
  }
  return true;
}

bool ScriptStorage::openScriptReader(const std::string &filename, ScriptReader &reader) {
  return openFileReader("/" + filename, reader);
}

bool ScriptStorage::openFileReader(const std::string &path, ScriptReader &reader) {
  if (!_mounted || reader.file)
    return false;
  auto *file = new (std::nothrow) lfs_file_t;
  if (!file) {
    ESP_LOGE(TAG, "Out of memory opening '%s'", path.c_str());
    return false;
  }
  if (lfs_file_open(_lfs, file, path.c_str(), LFS_O_RDONLY) != 0) {
    ESP_LOGE(TAG, "Failed to open '%s'", path.c_str());
    delete file;
    return false;
  }
  reader.file = file;
  return true;
}

const char *ScriptStorage::readScriptChunk(ScriptReader &reader, size_t *size) {
  *size = 0;
  if (!reader.file)
    return nullptr;
  lfs_ssize_t n = lfs_file_read(_lfs, static_cast<lfs_file_t *>(reader.file), reader.buf, sizeof(reader.buf));
  if (n <= 0)
    return nullptr;
  *size = (size_t) n;
  return reader.buf;
}

void ScriptStorage::closeScriptReader(ScriptReader &reader) {
  if (!reader.file)
    return;
  auto *file = static_cast<lfs_file_t *>(reader.file);
  lfs_file_close(_lfs, file);
  delete file;
  reader.file = nullptr;
}

bool ScriptStorage::writeScript(const std::string &filename, const std::string &content) {
  if (!_mounted)
    return false;
  lfs_file_t file;
  std::string path = "/" + filename;
  int err = lfs_file_open(_lfs, &file, path.c_str(), LFS_O_WRONLY | LFS_O_CREAT | LFS_O_TRUNC);
  if (err != 0) {
    ESP_LOGE(TAG, "Failed to open '%s' for write (%d)", path.c_str(), err);
    return false;
  }
  lfs_ssize_t written = lfs_file_write(_lfs, &file, content.data(), (lfs_size_t) content.size());
  int close_err = lfs_file_close(_lfs, &file);
  if (written != (lfs_ssize_t) content.size() || close_err != 0) {
    ESP_LOGE(TAG, "Failed to write '%s' (wrote %d of %u, close %d)", path.c_str(), (int) written,
             (unsigned) content.size(), close_err);
    return false;
  }
  return true;
}

bool ScriptStorage::openScriptWriter(const std::string &filename, ScriptWriter &writer) {
  if (!_mounted)
    return false;
  writer = ScriptWriter{};
  if (filename.size() > MAX_SCRIPT_BASENAME + 3)
    return false;
  int final_len = snprintf(writer.final_path, sizeof(writer.final_path), "/%s", filename.c_str());
  int temp_len = snprintf(writer.temp_path, sizeof(writer.temp_path), "/%s.tmp", filename.c_str());
  if (final_len < 0 || (size_t) final_len >= sizeof(writer.final_path) || temp_len < 0 ||
      (size_t) temp_len >= sizeof(writer.temp_path))
    return false;
  // Root scripts have no parent; web assets such as "web/index.html" do.
  if (!ensureParentDir_(writer.temp_path))
    return false;
  auto *file = new (std::nothrow) lfs_file_t;
  if (!file) {
    ESP_LOGE(TAG, "Out of memory opening '%s' for write", filename.c_str());
    return false;
  }
  if (lfs_file_open(_lfs, file, writer.temp_path, LFS_O_WRONLY | LFS_O_CREAT | LFS_O_TRUNC) != 0) {
    ESP_LOGE(TAG, "Failed to open '%s' for write", writer.temp_path);
    delete file;
    return false;
  }
  writer.file = file;
  return true;
}

bool ScriptStorage::writeScriptChunk(ScriptWriter &writer, const char *data, size_t len) {
  if (!writer.file || !data || writer.failed)
    return false;
  lfs_ssize_t written = lfs_file_write(_lfs, static_cast<lfs_file_t *>(writer.file), data, (lfs_size_t) len);
  if (written != (lfs_ssize_t) len) {
    writer.failed = true;
    return false;
  }
  writer.bytes += len;
  return true;
}

bool ScriptStorage::finishScriptWriter(ScriptWriter &writer) {
  if (!writer.file)
    return false;
  auto *file = static_cast<lfs_file_t *>(writer.file);
  int close_err = lfs_file_close(_lfs, file);
  delete file;
  writer.file = nullptr;
  if (writer.failed || close_err != 0) {
    lfs_remove(_lfs, writer.temp_path);
    return false;
  }
  if (lfs_rename(_lfs, writer.temp_path, writer.final_path) != 0) {
    ESP_LOGE(TAG, "Failed to finalize '%s'", writer.final_path);
    lfs_remove(_lfs, writer.temp_path);
    return false;
  }
  return true;
}

void ScriptStorage::abortScriptWriter(ScriptWriter &writer) {
  if (writer.file) {
    auto *file = static_cast<lfs_file_t *>(writer.file);
    lfs_file_close(_lfs, file);
    delete file;
    writer.file = nullptr;
  }
  if (writer.temp_path[0])
    lfs_remove(_lfs, writer.temp_path);
}

bool ScriptStorage::ensureParentDir_(const std::string &path) {
  size_t slash = path.find_last_of('/');
  if (slash == std::string::npos || slash == 0)
    return true;
  std::string dir = path.substr(0, slash);
  int err = lfs_mkdir(_lfs, dir.c_str());
  if (err == 0 || err == LFS_ERR_EXIST)
    return true;
  ESP_LOGE(TAG, "Failed to create directory '%s' (%d)", dir.c_str(), err);
  return false;
}

bool ScriptStorage::writeIfMissing(const std::string &filename, const std::string &content) {
  return writeIfMissing(filename.c_str(), content.data(), content.size());
}

bool ScriptStorage::writeIfMissing(const char *filename, const char *content, size_t size) {
  if (!filename)
    return false;
  std::string path = "/" + std::string(filename);
  return writeIfMissingPath(path.c_str(), content, size);
}

bool ScriptStorage::writeIfMissingPath(const char *path, const char *content, size_t size) {
  if (!_mounted || !path || !content)
    return false;
  // Cheap stat-based check: no content copy or write when the seeded file
  // already exists, so boot seeding does not fragment the ESP32 heap and
  // user-uploaded overrides are preserved across reboots.
  lfs_info info;
  if (lfs_stat(_lfs, path, &info) == 0) {
    if (info.type == LFS_TYPE_REG && info.size > 0)
      return true;
    if (info.type != LFS_TYPE_REG) {
      ESP_LOGE(TAG, "Seed path '%s' exists and is not a regular file", path);
      return false;
    }
    ESP_LOGW(TAG, "Replacing empty seed file '%s'", path);
  }
  if (!ensureParentDir_(path))
    return false;

  // Write to a sibling temp file and rename it into place so an interrupted
  // first-boot seed can never leave a truncated file behind.
  char temp_path[128];
  int temp_len = snprintf(temp_path, sizeof(temp_path), "%s.tmp", path);
  if (temp_len < 0 || (size_t) temp_len >= sizeof(temp_path)) {
    ESP_LOGE(TAG, "Seed path too long: '%s'", path);
    return false;
  }
  lfs_file_t file;
  if (lfs_file_open(_lfs, &file, temp_path, LFS_O_WRONLY | LFS_O_CREAT | LFS_O_TRUNC) != 0) {
    ESP_LOGE(TAG, "Failed to open '%s' for write", temp_path);
    return false;
  }
  lfs_ssize_t written = lfs_file_write(_lfs, &file, content, (lfs_size_t) size);
  int close_err = lfs_file_close(_lfs, &file);
  if (written != (lfs_ssize_t) size || close_err != 0) {
    ESP_LOGE(TAG, "Failed to write '%s' (wrote %d of %u, close %d)", temp_path, (int) written,
             (unsigned) size, close_err);
    lfs_remove(_lfs, temp_path);
    return false;
  }
  if (lfs_rename(_lfs, temp_path, path) != 0) {
    ESP_LOGE(TAG, "Failed to finalize seed file '%s'", path);
    lfs_remove(_lfs, temp_path);
    return false;
  }
  return true;
}
