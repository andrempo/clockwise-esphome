import os
import re
from pathlib import Path

import esphome.codegen as cg
import esphome.config_validation as cv
from esphome.components import display
from esphome.components import socket
from esphome.components import time
from esphome.const import CONF_ID
from esphome.core import CORE
from esphome.helpers import write_file_if_changed

clockwise_component_ns = cg.esphome_ns.namespace('clockwise_component')
ClockwiseComponent = clockwise_component_ns.class_('ClockwiseComponent', cg.Component)

# Pending files to be (re)written to build tree after copy_src_tree.
# copy_src_tree() walks <build>/src/esphome and deletes any file not in
# component.resources. Our wrappers/registry are generated, not static
# resources, so the first write in to_code() would be deleted by the later
# copy_src_tree() call in writer.write_cpp(). We work around this by
# monkey-patching copy_src_tree to re-write our files afterwards, so they
# live in the same folder as the rest of ESPHome's generated code
# (<build>/src/esphome/components/clockwise/ == alongside main.cpp/esphome.h)
# without needing to stage them in the source component dir.
_pending_build_files: dict[Path, str] = {}


def _ensure_writer_patched():
    try:
        import esphome.writer as writer
    except ImportError:
        return
    if getattr(writer.copy_src_tree, "_clockwise_patched", False):
        return
    orig = writer.copy_src_tree

    def patched_copy_src_tree():
        # PlatformIO's generated src/CMakeLists.txt globs sources without
        # CONFIGURE_DEPENDS. If a C++ clockface is removed from the yaml, its
        # cached build target still points at the old wrapper path. Keep an
        # empty placeholder there so the stale target compiles instead of
        # failing with "Source ... not found".
        wrapper_dir = CORE.relative_src_path("esphome", "components", "clockwise")
        pending = {p.resolve() for p in _pending_build_files}
        stale_wrappers = []
        if wrapper_dir.is_dir():
            for p in wrapper_dir.glob("clockface_wrapper_*.cpp"):
                if p.resolve() not in pending:
                    stale_wrappers.append(p)
        # Run original (copies static resources + may delete our earlier writes)
        result = orig()
        # Re-create our generated files in the build tree
        for p, content in _pending_build_files.items():
            p.parent.mkdir(parents=True, exist_ok=True)
            write_file_if_changed(p, content)
        for p in stale_wrappers:
            p.parent.mkdir(parents=True, exist_ok=True)
            write_file_if_changed(
                p,
                "// Removed clockface wrapper placeholder (safe after clean build).\n",
            )
        return result

    patched_copy_src_tree._clockwise_patched = True  # type: ignore[attr-defined]
    writer.copy_src_tree = patched_copy_src_tree  # type: ignore[assignment]

MATRIX_DISPLAY_CONFIG = 'matrix_display'
TIME_CONFIG = 'time'

# Clockfaces configuration
CONFIG_CLOCKFACES = 'clockfaces'
CONF_NAME = 'name'
CONF_SOURCE = 'source'
CONF_NEEDS_DOUBLE_BUFFER = 'needs_double_buffer'

# Standalone HTTP control panel
CONF_INITIAL_BRIGHTNESS = 'initial_brightness'
CONF_WEB_PANEL = 'web_panel'
CONF_PORT = 'port'
# One listener + two client sockets (browser + status poll/upload overlap).
WEB_PANEL_CLIENT_SOCKETS = 2

CLOCKFACE_SCHEMA = cv.Schema({
    cv.Required(CONF_NAME): cv.string,
    cv.Required(CONF_SOURCE): cv.string,
    cv.Optional(CONF_NEEDS_DOUBLE_BUFFER, default=False): cv.boolean,
})

WEB_PANEL_SCHEMA = cv.Schema({
    cv.Optional(CONF_PORT, default=80): cv.port,
})


def _consume_web_panel_sockets(config):
    socket.consume_sockets(WEB_PANEL_CLIENT_SOCKETS, "clockwise_web_panel")(config)
    socket.consume_sockets(1, "clockwise_web_panel", socket.SocketType.TCP_LISTEN)(config)
    # ESP-IDF's httpd reserves two UDP control sockets.
    socket.consume_sockets(2, "clockwise_web_panel", socket.SocketType.UDP)(config)
    return config


CONFIG_SCHEMA = cv.All(
    cv.Schema({
        cv.GenerateID(): cv.declare_id(ClockwiseComponent),
        cv.Required(MATRIX_DISPLAY_CONFIG): cv.use_id(display.Display),
        cv.Required(TIME_CONFIG): cv.use_id(time.RealTimeClock),
        cv.Optional(CONFIG_CLOCKFACES, default=[]): cv.ensure_list(CLOCKFACE_SCHEMA),
        cv.Optional(CONF_INITIAL_BRIGHTNESS, default=32): cv.int_range(min=0, max=255),
        cv.Optional(CONF_WEB_PANEL, default={}): WEB_PANEL_SCHEMA,
    }).extend(cv.COMPONENT_SCHEMA),
    _consume_web_panel_sockets,
)


def safe_name(name):
    """Convert a clockface name to a valid C++ identifier."""
    result = re.sub(r'[^a-zA-Z0-9]', '_', name)
    if result and result[0].isdigit():
        result = '_' + result
    return result or '_'


def _discover_cpp_files(source_path):
    """Recursively discover all .cpp files in a directory, sorted for determinism."""
    cpp_files = []
    if not os.path.isdir(source_path):
        return cpp_files
    for root, dirs, files in os.walk(source_path):
        # Exclude tooling and VCS dirs from traversal and from results
        dirs[:] = [d for d in dirs if d not in ('tools', '.git', '.claude', '.superpowers', 'docs', '.pio', 'build', '.esphome')]
        if '/tools/' in root or root.endswith('/tools'):
            continue
        dirs.sort()
        for f in sorted(files):
            if f.endswith('.cpp'):
                rel_path = os.path.relpath(os.path.join(root, f), source_path)
                if rel_path.startswith('tools/') or '/tools/' in rel_path:
                    continue
                cpp_files.append(rel_path)
    cpp_files.sort()
    return cpp_files


def _generate_wrapper(name, source_path, needs_double_buffer=False):
    """Generate a .cpp wrapper that includes all submodule .cpp files in one TU."""
    safe = safe_name(name)
    cpp_files = _discover_cpp_files(source_path)
    if not cpp_files:
        return None
    includes = ''.join(f'#include "{os.path.join(source_path, rel_path)}"\n' for rel_path in cpp_files)

    # Common cw-gfx-engine and cw-commons headers that must remain in global namespace.
    # Pre-included here so include guards skip them when clockface code re-includes them inside the unique namespace.
    shared_headers = [
        '<Arduino.h>',
        '<functional>',
        '<Object.h>',
        '<Locator.h>',
        '<EventBus.h>',
        '<EventTask.h>',
        '<Game.h>',
        '<Sprite.h>',
        '<Tile.h>',
        '<Macros.h>',
        '<ColorUtil.h>',
        '<ImageUtils.h>',
    ]
    shared_includes = '\n'.join(f'#include {h}' for h in shared_headers)

    return f'''// Auto-generated wrapper for clockface "{name}"
// Source: {source_path}
#include "IClockface.h"
#include "CWDateTime.h"
#include "clockface_manager.h"
#include <Adafruit_GFX.h>

// Pre-include shared library headers so they remain in global namespace.
// Include guards skip them when clockface code includes them inside the unique namespace below.
{shared_includes}

// Unique namespace prevents linker collision on class Clockface
// when multiple wrappers are compiled in the same project.
namespace {safe}_detail {{
{includes}
}}  // namespace {safe}_detail

class Face_{safe} : public IClockface {{
    {safe}_detail::Clockface _impl;

public:
    Face_{safe}(Adafruit_GFX* gfx) : _impl(gfx) {{}}
    void setup(CWDateTime* dt) override {{ _impl.setup(dt); }}
    // NOTE: forward every IClockface virtual here. A missing forward
    // silently falls back to the base default (e.g. beginFrame() no-op),
    // which shows up as stale-frame flashing, not a compile error.
    void beginFrame() override {{ _impl.beginFrame(); }}
    void update() override {{ _impl.update(); }}
    bool needsDoubleBuffer() const override {{ return {"true" if needs_double_buffer else "false"}; }}
}};

// Registration function called by clockface_registry.cpp
void registerFace_{safe}(ClockfaceManager& mgr, Adafruit_GFX* gfx) {{
    mgr.registerFace(new Face_{safe}(gfx), "{name}");
}}
'''


def _generate_registry_header(entries, wrapper_sources):
    """Generate clockface_registry.h -- declares the registration fn only."""
    lines = [
        '// Auto-generated clockface registry',
        '#pragma once',
        '',
        '#include "clockface_manager.h"',
        '#include <Adafruit_GFX.h>',
    ]
    lines.append('')
    lines.append('void registerAllFaces(ClockfaceManager& mgr, Adafruit_GFX* gfx);')
    return '\n'.join(lines) + '\n'


def _generate_registry_source(entries):
    """Generate clockface_registry.cpp -- calls per-wrapper registration functions."""
    lines = [
        '// Auto-generated clockface registry implementation',
        '#include "clockface_registry.h"',
    ]
    for name, var_name in entries:
        lines.append(f'void registerFace_{var_name}(ClockfaceManager& mgr, Adafruit_GFX* gfx);')
    lines.append('')
    lines.append('void registerAllFaces(ClockfaceManager& mgr, Adafruit_GFX* gfx) {')
    for name, var_name in entries:
        lines.append(f'    registerFace_{var_name}(mgr, gfx);')
    lines.append('}')
    return '\n'.join(lines) + '\n'


async def to_code(config):
    if CORE.is_esp32:
        from esphome.components.esp32 import include_builtin_idf_component

        # esp_http_server is excluded from IDF builds by default to save compile time.
        include_builtin_idf_component("esp_http_server")

    var = cg.new_Pvariable(config[CONF_ID])
    disp = await cg.get_variable(config[MATRIX_DISPLAY_CONFIG])
    cg.add(var.set_matrix_display(disp))
    time_rtc = await cg.get_variable(config[TIME_CONFIG])
    cg.add(var.set_time(time_rtc))
    cg.add(var.set_initial_brightness(config[CONF_INITIAL_BRIGHTNESS]))
    cg.add(var.set_web_panel_port(config[CONF_WEB_PANEL][CONF_PORT]))

    # Process clockfaces
    clockface_configs = config.get(CONFIG_CLOCKFACES, [])
    registry_entries = []

    # In-repo shared libs live next to this component (firmware/lib/...).
    # Registered here from the component location so clockwise.yaml stays
    # portable (no machine-specific absolute paths in versioned config).
    # cw-commons provides IClockface.h/CWDateTime.h used by the component;
    # cw-gfx-engine is only used by legacy C++ clockface wrappers, so skip it
    # when all faces are Berry scripts (the default).
    _component_dir = Path(__file__).resolve().parent
    _firmware_lib = _component_dir.parent.parent / "lib"
    _lib_names = ["cw-commons"]
    if clockface_configs:
        _lib_names.append("cw-gfx-engine")
    for _lib_name in _lib_names:
        _lib_path = _firmware_lib / _lib_name
        if _lib_path.is_dir():
            cg.add_library(_lib_name, None, f"symlink://{_lib_path}")

    # Berry scripting VM + littlefs (script clockface storage), pulled as
    # PlatformIO dependencies instead of vendored copies.
    #
    # Berry is pinned to a commit that still compiles in pure C with
    # BE_USE_PRECOMPILED_OBJECT=0 (newer upstream releases require generated
    # precompiled object tables). Our berry_conf.h and port/module-table glue
    # live in this component directory, hence the include flag below.
    cg.add_library(
        "berry",
        None,
        "https://github.com/berry-lang/berry.git#10dea6a6d1551b141c4de7e18c5593034c7b1e2b",
    )
    cg.add_build_flag(f"-I{_component_dir}")

    # littlefs from the PlatformIO registry (v2.11.6 bundles littlefs 2.11.3).
    cg.add_library("anurag3301/littlefs", "2.11.6")
    for _flag in (
        "-DLFS_THREADSAFE",
        "-DLFS_NO_DEBUG",
        "-DLFS_NO_WARN",
        "-DLFS_NO_ERROR",
        "-DLFS_NO_ASSERT",
    ):
        cg.add_build_flag(_flag)

    # Vendored Adafruit GFX core (gfx/): the registry GFX lib is Arduino-only
    # (depends on BusIO, excluded under esp-idf with lib_compat_mode=strict),
    # so the core class is vendored here and registered the same way as the
    # cw libs above. Only the core is vendored; SPITFT/GrayOLED are unused.
    _gfx_path = _component_dir / "gfx"
    if _gfx_path.is_dir():
        cg.add_library("cw-gfx-vendored", None, f"symlink://{_gfx_path}")

    # Arduino compat shim for esp-idf builds. Add this outside the clockface
    # loop so it is present even when every face is a Berry script (no legacy
    # C++ clockface sources).
    _compat_path = _component_dir / "arduino_compat"
    if _compat_path.is_dir():
        cg.add_build_flag(f"-I{_compat_path}")
        # Define ARDUINO from the first TU line so shared headers (e.g.
        # CWDateTime.h) take their Arduino branches no matter the include
        # order. ESPHome core keys off USE_ARDUINO (unset on esp-idf), so
        # this does not affect ESPHome itself.
        cg.add_build_flag("-DARDUINO=100")

    # Base directory for relative clockface sources: the yaml's own dir,
    # so sources stay valid regardless of the invoking CWD.
    _config_dir = getattr(CORE, "config_dir", None) or os.getcwd()

    for cf in clockface_configs:
        name = cf[CONF_NAME]
        source_path = cf[CONF_SOURCE]

        # Resolve symlink:// prefix
        if source_path.startswith('symlink://'):
            source_path = source_path[len('symlink://'):]

        # Expand ~ and env vars; resolve relative paths against the yaml dir
        source_path = os.path.expanduser(os.path.expandvars(source_path))
        if not os.path.isabs(source_path):
            source_path = os.path.join(str(_config_dir), source_path)
        source_path = os.path.realpath(source_path)

        # Validate source directory exists
        if not os.path.isdir(source_path):
            raise cv.Invalid(
                f"Clockface source directory does not exist: {source_path} "
                f"(configured for '{name}')"
            )

        # Generate wrapper file
        needs_db = cf.get(CONF_NEEDS_DOUBLE_BUFFER, False)
        wrapper_content = _generate_wrapper(name, source_path, needs_db)
        if wrapper_content is None:
            raise cv.Invalid(
                f"No .cpp files found in clockface source directory: {source_path} "
                f"(configured for '{name}')"
            )

        wrapper_filename = f"clockface_wrapper_{safe_name(name)}.cpp"
        # Write directly to ESPHome build tree (same folder as main.cpp / esphome.h)
        # CORE.relative_src_path("esphome/components/clockwise/...") == <build>/src/esphome/components/clockwise/...
        wrapper_path: Path = CORE.relative_src_path(
            "esphome", "components", "clockwise", wrapper_filename
        )
        wrapper_path.parent.mkdir(parents=True, exist_ok=True)
        write_file_if_changed(wrapper_path, wrapper_content)
        _pending_build_files[wrapper_path] = wrapper_content
        _ensure_writer_patched()

        # Check for gfx/ subdirectory and add its include path
        gfx_path = os.path.join(source_path, 'gfx')
        if os.path.isdir(gfx_path):
            cg.add_build_flag(f'-I{gfx_path}')

        var_name = safe_name(name)
        registry_entries.append((name, var_name))

    # Generate registry header (declaration only) - to build tree
    registry_content = _generate_registry_header(registry_entries, [])
    registry_path: Path = CORE.relative_src_path(
        "esphome", "components", "clockwise", "clockface_registry.h"
    )
    registry_path.parent.mkdir(parents=True, exist_ok=True)
    write_file_if_changed(registry_path, registry_content)
    _pending_build_files[registry_path] = registry_content
    _ensure_writer_patched()

    # Generate registry implementation (.cpp) that calls per-wrapper registration fns
    registry_impl = _generate_registry_source(registry_entries)
    registry_impl_path: Path = CORE.relative_src_path(
        "esphome", "components", "clockwise", "clockface_registry.cpp"
    )
    registry_impl_path.parent.mkdir(parents=True, exist_ok=True)
    write_file_if_changed(registry_impl_path, registry_impl)
    _pending_build_files[registry_impl_path] = registry_impl
    _ensure_writer_patched()

    # Generate built-in script table from <repo>/scripts/*.be. These are seeded
    # into littlefs on boot when missing (scripts uploadable at runtime via API
    # service override them; existing files are never overwritten).
    scripts_dir = _component_dir.parent.parent / "scripts"
    builtin_entries = []
    if scripts_dir.is_dir():
        for script_file in sorted(scripts_dir.glob("*.be")):
            builtin_entries.append((script_file.name, script_file.read_text(encoding="utf-8")))

    builtin_header = "#pragma once\n\nvoid seedBuiltinScripts();\n"
    header_path: Path = CORE.relative_src_path(
        "esphome", "components", "clockwise", "builtin_scripts.h"
    )
    header_path.parent.mkdir(parents=True, exist_ok=True)
    write_file_if_changed(header_path, builtin_header)
    _pending_build_files[header_path] = builtin_header
    _ensure_writer_patched()

    def _raw_literal(content, base="BERRYSRC"):
        delim = base
        while f'){delim}"' in content:
            delim += "X"
        return f'R"{delim}({content}){delim}"'

    builtin_lines = [
        "// Auto-generated by __init__.py from scripts/*.be",
        '#include "builtin_scripts.h"',
        '#include "script_storage.h"',
        '#include "freertos/FreeRTOS.h"',
        '#include "freertos/task.h"',
        '#include "esp_task_wdt.h"',
        "",
        "void seedBuiltinScripts() {",
        "  static const struct { const char *name; const char *content; size_t size; } kScripts[] = {",
    ]
    for sname, content in builtin_entries:
        cname = sname.replace("\\", "\\\\").replace('"', '\\"')
        clen = len(content.encode("utf-8"))
        builtin_lines.append(f'    {{"{cname}", {_raw_literal(content)}, {clen}}},')
    builtin_lines.extend([
        "  };",
        "  for (const auto &s : kScripts) {",
        "    ScriptStorage::instance().writeIfMissing(s.name, s.content, s.size);",
        "    esp_task_wdt_reset();  // feed task WDT while seeding all scripts",
        "    vTaskDelay(1);",
        "  }",
        "}",
        "",
    ])
    builtin_cpp = "\n".join(builtin_lines)
    builtin_cpp_path: Path = CORE.relative_src_path(
        "esphome", "components", "clockwise", "builtin_scripts.cpp"
    )
    builtin_cpp_path.parent.mkdir(parents=True, exist_ok=True)
    write_file_if_changed(builtin_cpp_path, builtin_cpp)
    _pending_build_files[builtin_cpp_path] = builtin_cpp
    _ensure_writer_patched()

    # Generate the embedded web panel seed from <repo>/web/index.html. Seeded
    # into littlefs at /web/index.html when missing so the UI can be updated
    # in place without rebuilding the firmware.
    web_index = _component_dir.parent.parent / "web" / "index.html"
    web_content = web_index.read_text(encoding="utf-8") if web_index.is_file() else ""

    web_header = "#pragma once\n\nvoid seedBuiltinWeb();\n"
    web_header_path: Path = CORE.relative_src_path(
        "esphome", "components", "clockwise", "builtin_web.h"
    )
    web_header_path.parent.mkdir(parents=True, exist_ok=True)
    write_file_if_changed(web_header_path, web_header)
    _pending_build_files[web_header_path] = web_header
    _ensure_writer_patched()

    web_cpp_lines = [
        "// Auto-generated by __init__.py from web/index.html",
        '#include "builtin_web.h"',
        '#include "script_storage.h"',
        "",
        "void seedBuiltinWeb() {",
        f"  static const char kHtml[] = {_raw_literal(web_content, 'WEBSRC')};",
        '  ScriptStorage::instance().writeIfMissingPath("/web/index.html", kHtml, sizeof(kHtml) - 1);',
        "}",
        "",
    ]
    web_cpp = "\n".join(web_cpp_lines)
    web_cpp_path: Path = CORE.relative_src_path(
        "esphome", "components", "clockwise", "builtin_web.cpp"
    )
    web_cpp_path.parent.mkdir(parents=True, exist_ok=True)
    write_file_if_changed(web_cpp_path, web_cpp)
    _pending_build_files[web_cpp_path] = web_cpp
    _ensure_writer_patched()

    await cg.register_component(var, config)
