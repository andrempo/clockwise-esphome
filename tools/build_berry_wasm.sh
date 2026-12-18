#!/usr/bin/env bash
# Build the Berry WebAssembly runtime used by the docs/ live preview.
#
# Output: docs/berry-runtime.js (ES module with the .wasm embedded).
# Uses the Berry sources already fetched by an ESPHome compile; run
# `uv run esphome compile clockwise.yaml` and `tools/preview_berry.py` once
# if .esphome/ has no Berry checkout. If emcc is unavailable locally but
# docker/podman is installed, this script re-runs itself in the official
# emscripten/emsdk image.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -z "${BERRY_WASM_IN_CONTAINER:-}" ]] && ! command -v emcc >/dev/null 2>&1; then
  if command -v docker >/dev/null 2>&1; then
    exec docker run --rm \
      -v "$ROOT":/src -w /src \
      -e BERRY_WASM_IN_CONTAINER=1 \
      emscripten/emsdk:latest \
      bash tools/build_berry_wasm.sh
  elif command -v podman >/dev/null 2>&1; then
    exec podman run --rm \
      -v "$ROOT":/src -w /src \
      -e BERRY_WASM_IN_CONTAINER=1 \
      docker.io/emscripten/emsdk:latest \
      bash tools/build_berry_wasm.sh
  else
    echo "error: emcc not found (install Emscripten or docker/podman)" >&2
    exit 1
  fi
fi

BUILD="$ROOT/.esphome/berry-wasm/build"
if [[ ! -f "$BUILD/src/berry.h" || ! -f "$BUILD/generate/be_const_strtab.h" ]]; then
  rm -rf "$BUILD"
  mkdir -p "$BUILD"
  if [[ -f "$ROOT/.esphome/berry-cli/build/src/berry.h" \
        && -f "$ROOT/.esphome/berry-cli/build/generate/be_const_strtab.h" ]]; then
    cp -a "$ROOT/.esphome/berry-cli/build/." "$BUILD/"
  else
    SRC="$(find "$ROOT/.esphome/build" -maxdepth 8 -type d -path '*/.piolibdeps/*/berry' 2>/dev/null | head -n 1 || true)"
    if [[ -z "$SRC" || ! -f "$SRC/src/berry.h" ]]; then
      echo "error: Berry sources not found under .esphome/build/." >&2
      echo "Run 'uv run esphome compile clockwise.yaml' first." >&2
      exit 1
    fi
    cp -a "$SRC/." "$BUILD/"
    # The code generator needs <cstdint> on modern toolchains.
    for rel in tools/coc/coc_string.h tools/coc/str_build.h; do
      if [[ -f "$BUILD/$rel" ]] && ! grep -q '#include <cstdint>' "$BUILD/$rel"; then
        sed -i '1i #include <cstdint>' "$BUILD/$rel"
      fi
    done
    make -C "$BUILD/tools/coc" -j"$(nproc 2>/dev/null || echo 2)" >/dev/null
    mkdir -p "$BUILD/generate"
    "$BUILD/tools/coc/coc" -i "$BUILD/src" -c "$BUILD/default/berry_conf.h" -o "$BUILD/generate"
  fi
fi

rm -f "$BUILD"/src/*.o "$BUILD"/src/*.d "$BUILD"/default/*.o "$BUILD"/default/*.d

ENVIRONMENT="${BERRY_WASM_ENVIRONMENT:-web}"
OUT="${BERRY_WASM_OUT:-$ROOT/docs/berry-runtime.js}"

emcc -O2 -std=c99 \
  -I "$BUILD/src" -I "$BUILD/default" -I "$BUILD/generate" \
  "$BUILD"/src/*.c \
  "$ROOT/tools/berry_wasm/host.c" \
  -sMODULARIZE=1 \
  -sEXPORT_ES6=1 \
  -sEXPORT_NAME=createBerryRuntime \
  -sSINGLE_FILE=1 \
  -sENVIRONMENT="$ENVIRONMENT" \
  -sALLOW_MEMORY_GROWTH=1 \
  -sINITIAL_MEMORY=4MB \
  -sSTACK_SIZE=262144 \
  -sEXPORTED_FUNCTIONS='["_cw_load","_cw_update","_cw_set_time","_cw_fb","_cw_error"]' \
  -sEXPORTED_RUNTIME_METHODS='["ccall","UTF8ToString","HEAPU16"]' \
  -o "$OUT"

echo "built $OUT ($(du -h "$OUT" | cut -f1))"
