# Live browser preview (docs/ gallery)

The GitHub Pages gallery in `docs/` runs each clockface's **unmodified Berry
script in the browser** when a face is clicked. There is no server-side
execution and no GIF-as-live-preview: the page fetches the `.be` source from
raw GitHub and executes it on a 64×64 RGB565 framebuffer inside a
WebAssembly build of the same Berry VM used by the firmware.

If WebAssembly or the raw fetch fails (for example a face script that has not
been pushed to `main` yet), the lightbox hides the canvas and falls back to
the existing animated GIF.

## Files

| File | Role |
| --- | --- |
| `docs/berry-runtime.js` | **Generated, committed** ES module containing the Berry VM + host C compiled by Emscripten with the `.wasm` embedded. Do not edit by hand. |
| `tools/berry_wasm/host.c` | C host that implements the `cw_*` API (`cw_clear`, `cw_fill_rect`, `cw_text`, `cw_clock_text`, `cw_rgb`, `cw_draw_rle`, `cw_digits`, …) against a 64×64 RGB565 framebuffer, the 5×7 font and a host-controlled clock. Exports `cw_load`, `cw_update`, `cw_set_time`, `cw_fb`, `cw_error` to JS. |
| `tools/build_berry_wasm.sh` | Rebuilds `docs/berry-runtime.js`. Uses local `emcc` if present, otherwise re-runs in the `emscripten/emsdk` Docker/Podman image. |
| `docs/index.html` | Gallery markup; lightbox contains `<canvas id="lb-canvas">`, the fallback `<img id="lb-gif">`, LED grid and the `Live Berry VM` badge. |
| `docs/app.js` | Builds the gallery, fetches scripts from raw GitHub, dynamically imports `./berry-runtime.js`, runs the script at ~30 fps, converts RGB565 to canvas pixels, handles cancellation/fallback and caches runtime/script fetches. |
| `docs/style.css` | Styles for the live canvas, badge and lightbox layout. |
| `tools/preview_berry.py` | Host mock + GIF generator used for card previews and fallback GIFs. Keep its mock in sync with `components/clockwise/script_clockface.cpp` and `tools/berry_wasm/host.c`. |
| `components/clockwise/script_clockface.cpp` | Firmware implementation of the `cw_*` API. It is **not** compiled directly into the WASM binary; `host.c` mirrors its behavior. |

`tools/berry_wasm/host.c` includes `components/clockwise/gfx/glcdfont.c` and
`components/clockwise/clock_digits.h` by relative path at compile time, so the
browser preview uses the same 5×7 text font and shared clock-digit glyph tables
as the firmware.

## How the live preview runs

1. `docs/app.js` lazily imports `./berry-runtime.js` the first time a face is
   opened and creates a single Emscripten Berry VM instance.
2. It fetches `https://raw.githubusercontent.com/andrempo/clockwise-esphome/main/scripts/<script>.be`
   (`RAW_SCRIPTS` in `docs/app.js`), caching successful script text in memory.
3. Before loading the script it passes the browser's current local time
   (`Date` hour/minute/second/day/month/weekday and monotonic `performance.now()`
   for `cw_millis()`) via `cw_set_time`.
4. `cw_load` creates a fresh Berry VM, registers the firmware-identical `cw_*`
   functions, compiles/runs the script and calls optional `setup()`.
5. A `requestAnimationFrame` loop updates the time, calls `cw_update()` roughly
   every 33 ms (the firmware's ~30 fps cadence), reads the 64×64 RGB565
   framebuffer pointer from WASM memory and paints an `ImageData` on the canvas.
6. Closing the lightbox, or switching faces, cancels the loop and invalidates the
   current async load token so stale fetches/runtime updates cannot draw.
7. On any runtime/fetch error the warning is logged and the lightbox shows the
   current face's animated GIF (`#lb-gif`) instead, hiding the live badge.

The WebAssembly module has no DOM, filesystem or network access; its Berry port
hooks stub the file API. Only the script source comes from the raw GitHub fetch.

## Building the runtime in the future

One-time prerequisite: the Berry sources must exist under `.esphome/`. A normal
firmware compile fetches them:

```bash
uv run esphome compile clockwise.yaml
```

Then rebuild the browser runtime whenever needed:

```bash
bash tools/build_berry_wasm.sh          # -> docs/berry-runtime.js
```

The script:

- re-uses `.esphome/berry-wasm/build/` as a cached Berry source/generated-header
  checkout (creating it from `.esphome/berry-cli/build/` or
  `.esphome/build/*/.piolibdeps/*/berry` if missing);
- works with local `emcc`, or automatically runs inside the
  `emscripten/emsdk:latest` Docker image when `emcc` is not on `PATH`
  (`docker` or `podman` needed);
- emits an ES module with the wasm embedded (`-sSINGLE_FILE=1`), exported as
  `createBerryRuntime`, with `cw_load`, `cw_update`, `cw_set_time`, `cw_fb`,
  `cw_error` and `HEAPU16`/`ccall` available to `docs/app.js`.

Commit the regenerated `docs/berry-runtime.js` — GitHub Pages serves the files
committed under `docs/`, it does not compile anything at deploy time.

For local browser testing serve `docs/` directly:

```bash
python3 -m http.server 8123 --directory docs
# open http://127.0.0.1:8123/index.html and click a face
```

Note: live playback fetches scripts from raw GitHub `main`. Scripts that are
new or modified locally but not pushed to `main` will 404 in the live preview
and fall back to the GIF until pushed. During development you can temporarily
change `RAW_SCRIPTS` in `docs/app.js` to a branch/URL, but remember to restore
`main` before committing.

## When do I need to change which files?

| Change | Files to update | Rebuild `docs/berry-runtime.js`? |
| --- | --- | --- |
| Add a clockface to the site | Add `scripts/<name>.be` and push it to `main`; add an entry to `FACES` in `docs/app.js` (`id`, `name`, `category`, `accent`, `gif`, `script`, `desc`, `tags`); generate `docs/<name>-preview.gif` with `tools/preview_berry.py` (used on cards and as fallback). | No |
| Change an existing Berry clockface | Edit `scripts/<name>.be` and push to `main`; optionally regenerate its GIF for the card/fallback. Live preview picks up the raw `main` file on the next open (or on reload once cached). | No |
| Change site layout, copy, badge, styling or fetch URL/branch | `docs/index.html`, `docs/style.css`, `docs/app.js` (`RAW_SCRIPTS` for the raw GitHub base URL). | No |
| Change a firmware `cw_*` function, its signature, or add a new one in `components/clockwise/script_clockface.cpp` | Mirror the change in `tools/berry_wasm/host.c` (and normally in `tools/preview_berry.py`'s Berry mock so GIFs stay consistent); update `docs/live-preview.md` / API docs if the public API changed. | **Yes** — run `bash tools/build_berry_wasm.sh` and commit `docs/berry-runtime.js` |
| Change drawing primitive semantics or the `cw_*` host clock/random behavior | Update the matching implementation in `tools/berry_wasm/host.c` and `tools/preview_berry.py`; verify frames match between the WASM runtime and the Python mock; regenerate affected GIFs if needed. | **Yes** |
| Change the 5×7 font in `components/clockwise/gfx/glcdfont.c`, the shared digit tables/styles in `components/clockwise/clock_digits.h`, or size/notification constants used by host helpers | `tools/berry_wasm/host.c` includes the font and `clock_digits.h` at build time; keep `CW_W`/`CW_H`/safe-height logic in sync, mirror digit styles in `preview_berry.py`, and regenerate GIFs if output changed. | **Yes** |
| Update the pinned Berry interpreter/configuration used by the WASM build | Rebuild after the new Berry sources are fetched; adjust `tools/berry_wasm/host.c` port hooks/module table if Berry API/ports changed. | **Yes** |
| Edit only `tools/berry_wasm/host.c` (fixes/optimizations) | Ensure the same behavior is reflected in firmware `script_clockface.cpp` and `preview_berry.py` if it affects visible output. | **Yes** |

### Quick verification checklist after changing the WASM runtime

```bash
node --check docs/app.js
bash tools/build_berry_wasm.sh
# serve docs/ and click a few faces in the lightbox
python3 -m http.server 8123 --directory docs
```

For an exact rendering check of a script, run the same script through
`tools/preview_berry.py` and compare sampled frames with the live canvas (the
host mock and `host.c` are designed to produce identical RGB565 pixels for the
same simulated time step).
