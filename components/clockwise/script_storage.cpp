#include "script_storage.h"

#include "esphome/core/log.h"
#include "esp_partition.h"
#include "lfs.h"

#include <algorithm>
#include <cstring>
#include <new>

static const char *TAG = "clockwise.storage";
static const char *PARTITION_LABEL = "scripts";
static const size_t BLOCK_SIZE = 4096;

namespace {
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
  if (base.empty())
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
  if (!_mounted || reader.file)
    return false;
  auto *file = new (std::nothrow) lfs_file_t;
  if (!file) {
    ESP_LOGE(TAG, "Out of memory opening script '%s'", filename.c_str());
    return false;
  }
  std::string path = "/" + filename;
  if (lfs_file_open(_lfs, file, path.c_str(), LFS_O_RDONLY) != 0) {
    ESP_LOGE(TAG, "Failed to open script '%s'", path.c_str());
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

bool ScriptStorage::writeIfMissing(const std::string &filename, const std::string &content) {
  return writeIfMissing(filename.c_str(), content.data(), content.size());
}

bool ScriptStorage::writeIfMissing(const char *filename, const char *content, size_t size) {
  if (!_mounted || !filename || !content)
    return false;
  // Cheap stat-based check: no heap allocation when the seeded file is already
  // intact, so boot seeding does not fragment the ESP32 heap.
  std::string path = "/" + std::string(filename);
  lfs_info info;
  if (lfs_stat(_lfs, path.c_str(), &info) == 0) {
    if (info.type == LFS_TYPE_REG && info.size == (lfs_size_t) size)
      return true;
    ESP_LOGW(TAG, "Repairing truncated script '%s' (%u != %u bytes)", filename, (unsigned) info.size,
             (unsigned) size);
  }
  // Keep an existing (possibly user-updated) file, but repair a truncated seed
  // left behind if boot/seeding was interrupted mid-write; write the missing
  // or broken file without allocating a full std::string copy.
  lfs_file_t file;
  if (lfs_file_open(_lfs, &file, path.c_str(), LFS_O_WRONLY | LFS_O_CREAT | LFS_O_TRUNC) != 0) {
    ESP_LOGE(TAG, "Failed to open '%s' for write", path.c_str());
    return false;
  }
  lfs_ssize_t written = lfs_file_write(_lfs, &file, content, (lfs_size_t) size);
  int close_err = lfs_file_close(_lfs, &file);
  if (written != (lfs_ssize_t) size || close_err != 0) {
    ESP_LOGE(TAG, "Failed to write '%s' (wrote %d of %u, close %d)", filename, (int) written,
             (unsigned) size, close_err);
    return false;
  }
  return true;
}
