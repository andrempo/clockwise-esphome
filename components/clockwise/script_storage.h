#pragma once

#include <cstddef>
#include <string>
#include <vector>

#include "esp_partition.h"

struct lfs;
struct lfs_config;

// Pull-based stream for feeding Berry's parser straight from littlefs without
// requiring a large contiguous source buffer on the (fragmented) ESP32 heap.
struct ScriptReader {
  void *file{nullptr};
  char buf[256];
};

// Streaming writer for HTTP uploads: writes to "<name>.tmp" and atomically
// renames over the final file on finish so a dropped connection never
// truncates an existing script.
struct ScriptWriter {
  void *file{nullptr};
  char final_path[80]{};
  char temp_path[84]{};
  size_t bytes{0};
  bool failed{false};
};

class ScriptStorage {
 public:
  static ScriptStorage &instance();

  // Mount (formatting on first use if needed) the "littlefs" data partition.
  bool init();
  bool mounted() const { return _mounted; }

  // Returns sorted list of "*.be" filenames in the filesystem root.
  std::vector<std::string> listScripts();
  bool readScript(const std::string &filename, std::string &out);
  bool openScriptReader(const std::string &filename, ScriptReader &reader);
  bool openFileReader(const std::string &path, ScriptReader &reader);
  const char *readScriptChunk(ScriptReader &reader, size_t *size);
  void closeScriptReader(ScriptReader &reader);
  bool writeScript(const std::string &filename, const std::string &content);
  bool openScriptWriter(const std::string &filename, ScriptWriter &writer);
  bool writeScriptChunk(ScriptWriter &writer, const char *data, size_t len);
  bool finishScriptWriter(ScriptWriter &writer);
  void abortScriptWriter(ScriptWriter &writer);
  bool writeIfMissing(const std::string &filename, const std::string &content);
  bool writeIfMissing(const char *filename, const char *content, size_t size);
  // Absolute path variant used for built-in assets such as /web/index.html.
  // Creates missing parent directories.
  bool writeIfMissingPath(const char *path, const char *content, size_t size);
  bool exists(const std::string &filename);

  // Accepts "name" or "name.be"; returns normalized filename ("name.be")
  // or empty string if invalid (allowed chars: [A-Za-z0-9_-], max 48 chars).
  static std::string normalizeFilename(const std::string &name);

 private:
  ScriptStorage() = default;
  bool mount_();
  bool ensureParentDir_(const std::string &path);

  lfs *_lfs{nullptr};
  lfs_config *_cfg{nullptr};
  const esp_partition_t *_partition{nullptr};
  bool _mounted{false};
};
