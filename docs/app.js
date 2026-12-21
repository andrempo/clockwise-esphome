(() => {
  "use strict";

  const REPO = "https://github.com/andrempo/clockwise-esphome";
  const RAW_SCRIPTS = "https://raw.githubusercontent.com/andrempo/clockwise-esphome/main/scripts/";

  const FACES = [
    {
      id: "house",
      name: "House",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#ff9f5a",
      gif: "house-preview.gif",
      script: "house.be",
      desc: "A lakeside cottage cycles through night, sunrise, day and sunset — with clouds, birds, a drifting duck, rain and shooting stars.",
      tags: ["Procedural", "Landscape"],
    },
    {
      id: "glyphrain",
      name: "Glyph Rain",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#45ff9a",
      gif: "glyphrain-preview.gif",
      script: "glyphrain.be",
      desc: "Falling glyph columns with bright heads, phosphor tails and depth-layered parallax. The clock hides quietly inside the stream.",
      tags: ["Retro", "Rain"],
    },
    {
      id: "brickbreaker",
      name: "Brickbreaker",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ff6b8b",
      gif: "brickbreaker-preview.gif",
      script: "brickbreaker.be",
      desc: "A retro brick-breaker with an autonomous paddle, colour-striped walls, shatter particles and a big blinking HH:MM above the action.",
      tags: ["Arcade", "Retro"],
    },
    {
      id: "blockstack",
      name: "Blockstack",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#a78bfa",
      gif: "blockstack-preview.gif",
      script: "blockstack.be",
      desc: "A self-playing 10×16 block-stacking board with a heuristic AI, line clears, next-piece preview and a compact two-line clock beside the stack.",
      tags: ["Arcade", "Puzzle"],
    },
    {
      id: "rockfield",
      name: "Rockfield",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ffe27a",
      gif: "rockfield-preview.gif",
      script: "rockfield.be",
      desc: "A wireframe ship takes one shot per clock second at splitting asteroids, with thruster flicker, particle bursts and ever-faster waves.",
      tags: ["Arcade", "Space"],
    },
    {
      id: "retroracer",
      name: "Retroracer",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ffd83c",
      gif: "retroracer-preview.gif",
      script: "retroracer.be",
      desc: "A 16-bit arcade racer: pseudo-3D road bends and scrolls past pines and marker poles while a red sports coupe hugs the tarmac beneath a compact yellow HH:MM HUD.",
      tags: ["Retro", "Racing"],
    },
    {
      id: "riverrun",
      name: "Riverrun",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#4fa8ff",
      gif: "riverrun-preview.gif",
      script: "riverrun.be",
      desc: "A classic top-down river run: a jet winds between green banks, blasts helicopters, patrol boats and enemy jets, collects fuel depots and blows open bridges beneath a compact HH:MM HUD.",
      tags: ["Retro", "Shooter"],
    },
    {
      id: "muncher",
      name: "Muncher",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ffe14d",
      gif: "muncher-preview.gif",
      script: "muncher.be",
      desc: "A round yellow muncher gobbles pellets through a glowing maze while the ghosts give chase and the clock ticks on.",
      tags: ["Arcade", "Retro"],
    },
    {
      id: "christmas",
      name: "Christmas",
      category: "seasonal",
      categoryLabel: "Seasonal",
      accent: "#5bd6ff",
      gif: "christmas-preview.gif",
      script: "christmas.be",
      desc: "Snow drifts past a twinkling, ornament-covered tree while stars shimmer around a small corner clock.",
      tags: ["Seasonal", "Festive"],
    },
    {
      id: "station",
      name: "Station",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#ffb84d",
      gif: "station-preview.gif",
      script: "station.be",
      desc: "A golden-hour railway platform with a glowing departure-board clock, a drifting train and warm sunset light.",
      tags: ["Landscape", "Ambient"],
    },
    {
      id: "plumber",
      name: "Plumber",
      category: "classic",
      categoryLabel: "Classic",
      accent: "#59b4ff",
      gif: "plumber-preview.gif",
      script: "plumber.be",
      desc: "Clouds drift over rolling hills as two bouncing blocks hold the hour and minute, and a little hero leaps every minute.",
      tags: ["Classic", "Platformer"],
    },
    {
      id: "beagle",
      name: "Beagle",
      category: "classic",
      categoryLabel: "Classic",
      accent: "#f4e6c8",
      gif: "beagle-preview.gif",
      script: "beagle.be",
      desc: "A sleepy beagle lounges on his red doghouse under a crescent moon while a little bird and a drowsy clock keep time.",
      tags: ["Classic", "Characters"],
    },
    {
      id: "alienmarch",
      name: "Alienmarch",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#5cff8a",
      gif: "alienmarch-preview.gif",
      script: "alienmarch.be",
      desc: "A formation of pixel aliens marches across the screen while a green laser cannon picks them off, bunkers erode and a red saucer darts past for bonus points.",
      tags: ["Arcade", "Space"],
    },
    {
      id: "aquarium",
      name: "Aquarium",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#22d3c5",
      gif: "aquarium-preview.gif",
      script: "aquarium.be",
      desc: "A calm underwater tank with swaying kelp, rising bubbles, a clownfish, blue fish, a puffer and a crab on the sand, with the time tucked onto a small wooden plaque.",
      tags: ["Ambient", "Nature"],
    },
    {
      id: "astronomy",
      name: "Astronomy",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#7aa7ff",
      gif: "astronomy-preview.gif",
      script: "astronomy.be",
      desc: "The sky blends through night, dawn, day and sunset while the sun and a phase-accurate moon follow a celestial arc above hills and a tiny glowing observatory dome.",
      tags: ["Ambient", "Cosmos"],
    },
    {
      id: "bauhaus",
      name: "Bauhaus",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#ff4d3d",
      gif: "bauhaus-preview.gif",
      script: "bauhaus.be",
      desc: "A geometric block-and-circle composition morphs every minute, rotates through six bold hourly palettes and frames a compact geometric time placard.",
      tags: ["Design", "Geometric"],
    },
    {
      id: "blastmaze",
      name: "Blastmaze",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ff7a3d",
      gif: "blastmaze-preview.gif",
      script: "blastmaze.be",
      desc: "A tiny bomber navigates a brick-and-steel maze, planting fuse bombs that clear crates in cross-shaped flames while balloon enemies drift through the corridors.",
      tags: ["Arcade", "Maze"],
    },
    {
      id: "desertrun",
      name: "Desertrun",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#e6e2d3",
      gif: "desertrun-preview.gif",
      script: "desertrun.be",
      desc: "A monochrome pixel T-Rex auto-jumps cacti and pterodactyls over scrolling desert ground and drifting clouds, restarting after a blinking game-over banner.",
      tags: ["Retro", "Runner"],
    },
    {
      id: "flux",
      name: "Flux",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ffb347",
      gif: "flux-preview.gif",
      script: "flux.be",
      desc: "A stainless retro time-machine car idles on a neon outrun road at dusk with a pulsing flux capacitor, purple sky, retro sun and a compact green time-circuit readout.",
      tags: ["Retro", "Sci-fi"],
    },
    {
      id: "gears",
      name: "Gears",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#d4a64a",
      gif: "gears-preview.gif",
      script: "gears.be",
      desc: "Brass, copper and steel gears mesh and spin inside a wooden watchmaker cabinet while a small dial keeps accurate hands and a copper pendulum swings.",
      tags: ["Clockwork", "Steampunk"],
    },
    {
      id: "hillrunner",
      name: "Hillrunner",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#4cc9f0",
      gif: "hillrunner-preview.gif",
      script: "hillrunner.be",
      desc: "A blue hedgehog dashes through checkered green hills, palms, waterfalls and spinning golden rings, launching into spin-ball jumps to collect the ring above him.",
      tags: ["Retro", "Runner"],
    },
    {
      id: "junglerun",
      name: "Junglerun",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#4cbb6c",
      gif: "junglerun-preview.gif",
      script: "junglerun.be",
      desc: "A jungle explorer swings on vines over a crocodile pond, hops logs and quicksand and snatches a gold sack while the time sits carved on a corner stone plaque.",
      tags: ["Retro", "Adventure"],
    },
    {
      id: "kaleidoscope",
      name: "Kaleidoscope",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#ff4fc3",
      gif: "kaleidoscope-preview.gif",
      script: "kaleidoscope.be",
      desc: "An eight-fold mirrored stained-glass pattern of rings, spokes and diamond facets flows through rainbow colors around a small dark medallion with the time.",
      tags: ["Abstract", "Colorful"],
    },
    {
      id: "mandelbrot",
      name: "Mandelbrot",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#43d9ff",
      gif: "mandelbrot-preview.gif",
      script: "mandelbrot.be",
      desc: "A filament-rich Mandelbrot valley fills the matrix in 32-by-32 blocks, its palette cycling through navy, teal, gold and magenta while slowly zooming in and out.",
      tags: ["Fractal", "Hypnotic"],
    },
    {
      id: "orbradar",
      name: "Orbradar",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#ff9f1c",
      gif: "orbradar-preview.gif",
      script: "orbradar.be",
      desc: "A round radar prop with a green scope, range rings, rotating sweep beam and seven pulsing orange orbs, with the time in a tiny central readout.",
      tags: ["Sci-fi", "Radar"],
    },
    {
      id: "pinball",
      name: "Pinball",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#ff5c7a",
      gif: "pinball-preview.gif",
      script: "pinball.be",
      desc: "A lively neon pinball table with chasing cabinet LEDs, rollover lanes, flashing pop bumpers, slingshots, auto-flippers and a glowing ball that drains and relaunches.",
      tags: ["Arcade", "Pinball"],
    },
    {
      id: "pixbattle",
      name: "Pixbattle",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#9be56b",
      gif: "pixbattle-preview.gif",
      script: "pixbattle.be",
      desc: "A handheld-style monster battle with original pixel critters trading lunges, projectiles and HP hits inside a bordered dialogue box that carries the time.",
      tags: ["Retro", "RPG"],
    },
    {
      id: "sonic",
      name: "Sonic",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#3b82f6",
      gif: "sonic-preview.gif",
      script: "sonic.be",
      desc: "A Green Hill-style runner scene with checkered hills, a waterfall, palm trees and golden rings, while a blue hedgehog collects rings beside a compact HH:MM HUD.",
      tags: ["Arcade", "Platformer"],
    },
    {
      id: "riverhop",
      name: "Riverhop",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#58d68d",
      gif: "riverhop-preview.gif",
      script: "riverhop.be",
      desc: "A pixel frog hops across traffic lanes, rides logs and diving turtles across the river and aims for the lily pads while avoiding being squashed.",
      tags: ["Arcade", "Crossing"],
    },
    {
      id: "snakelcd",
      name: "Snakelcd",
      category: "arcade",
      categoryLabel: "Arcade",
      accent: "#9fcc3b",
      gif: "snakelcd-preview.gif",
      script: "snakelcd.be",
      desc: "A monochrome green-grey handheld LCD screen with signal bars, battery icon and tiny status-bar time, where a self-playing snake eats, grows and levels up.",
      tags: ["Retro", "Handheld"],
    },
    {
      id: "life",
      name: "Life",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#7df9ff",
      gif: "life-preview.gif",
      script: "life.be",
      desc: "A living Conway's Game of Life grid rendered as glowing 2×2 cells, with age-fading colors, classic pattern re-seeding and a large HH:MM panel over the evolving colony.",
      tags: ["Procedural", "Cellular"],
    },
    {
      id: "coral",
      name: "Coral",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#ff6a5a",
      gif: "coral-preview.gif",
      script: "coral.be",
      desc: "A Gray-Scott reaction-diffusion reef blooms in 2×2 blocks as slowly drifting feed and kill rates shift it between coral, maze and bubble patterns beneath a compact HH:MM patch.",
      tags: ["Procedural", "Reaction-diffusion"],
    },
    {
      id: "wind",
      name: "Wind",
      category: "ambient",
      categoryLabel: "Ambient",
      accent: "#b06cff",
      gif: "wind-preview.gif",
      script: "wind.be",
      desc: "A curl-flow particle field sails 150 particles through shifting swirls, leaving fading 2×2 neon trails behind a crisp top-center HH:MM card.",
      tags: ["Procedural", "Particles"],
    },
  ];

  const CATEGORIES = [
    { id: "all", label: "All" },
    { id: "ambient", label: "Ambient" },
    { id: "arcade", label: "Arcade" },
    { id: "classic", label: "Classic" },
    { id: "seasonal", label: "Seasonal" },
  ];

  const pad = (n) => String(n).padStart(2, "0");
  const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");

  document.querySelectorAll("[data-face-count]").forEach((el) => {
    el.textContent = String(FACES.length);
  });

  const arrowIcon = (size = 13) =>
    `<svg viewBox="0 0 24 24" width="${size}" height="${size}" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M7 17 17 7m0 0H8m9 0v9"/></svg>`;

  /* ---------------- Hero device ---------------- */

  const heroGif = document.getElementById("hero-gif");
  const heroButton = document.getElementById("hero-button");
  const heroName = document.getElementById("hero-name");
  const heroCount = document.getElementById("hero-count");
  const heroVisual = document.querySelector(".hero-visual");
  const deviceScreen = heroButton ? heroButton.querySelector(".device-screen") || heroButton : null;

  let heroIndex = 0;
  let heroTimer = null;
  let heroSwapTimer = null;

  function updateHero(index, animate) {
    const face = FACES[index];
    heroIndex = index;

    const apply = () => {
      if (heroGif) {
        heroGif.src = face.gif;
        heroGif.alt = `${face.name} clockface preview`;
      }
      if (heroName) heroName.textContent = face.name;
      if (heroCount) heroCount.textContent = `${pad(index + 1)} / ${pad(FACES.length)}`;
      if (heroVisual) heroVisual.style.setProperty("--hero-accent", face.accent);
      if (heroButton) heroButton.setAttribute("aria-label", `Show the next clockface (now: ${face.name})`);
      if (deviceScreen) deviceScreen.classList.remove("is-swapping");
    };

    window.clearTimeout(heroSwapTimer);

    if (animate && !reducedMotion.matches && deviceScreen) {
      deviceScreen.classList.add("is-swapping");
      heroSwapTimer = window.setTimeout(apply, 180);
    } else {
      apply();
    }
  }

  function nextHero() {
    updateHero((heroIndex + 1) % FACES.length, true);
  }

  function stopHeroTimer() {
    window.clearInterval(heroTimer);
    heroTimer = null;
  }

  function startHeroTimer() {
    stopHeroTimer();
    if (reducedMotion.matches) return;
    heroTimer = window.setInterval(nextHero, 4200);
  }

  if (heroButton && heroGif) {
    updateHero(0, false);

    heroButton.addEventListener("click", () => {
      nextHero();
      startHeroTimer();
    });

    heroButton.addEventListener("mouseenter", stopHeroTimer);
    heroButton.addEventListener("mouseleave", startHeroTimer);
    heroButton.addEventListener("focus", stopHeroTimer);
    heroButton.addEventListener("blur", startHeroTimer);

    startHeroTimer();

    // Warm the cache for the hero rotation once the page has loaded.
    window.addEventListener("load", () => {
      window.setTimeout(() => {
        FACES.forEach((face) => {
          const img = new Image();
          img.src = face.gif;
        });
      }, 600);
    });
  }

  /* ---------------- Gallery ---------------- */

  const filterBar = document.getElementById("filter-bar");
  const facesGrid = document.getElementById("faces-grid");
  let activeFilter = "all";

  function renderFilters() {
    if (!filterBar) return;

    filterBar.innerHTML = CATEGORIES.map((cat) => {
      const count =
        cat.id === "all"
          ? FACES.length
          : FACES.filter((face) => face.category === cat.id).length;
      const active = cat.id === activeFilter;
      return `
        <button
          class="filter-btn${active ? " is-active" : ""}"
          type="button"
          aria-pressed="${active}"
          data-filter="${cat.id}"
        >
          ${cat.label}
          <span class="filter-count">${count}</span>
        </button>`;
    }).join("");
  }

  function cardMarkup(face, order) {
    const originalIndex = FACES.indexOf(face);
    const tags = face.tags.map((tag) => `<span class="tag">${tag}</span>`).join("");
    return `
      <article class="face-card" style="--accent: ${face.accent}; --i: ${order}">
        <button class="face-preview" type="button" data-open="${face.id}" aria-label="Open ${face.name} preview">
          <span class="face-screen">
            <img src="${face.gif}" alt="${face.name} clockface preview" width="256" height="256" loading="lazy" decoding="async">
            <span class="led-grid" aria-hidden="true"></span>
          </span>
          <span class="face-index">${pad(originalIndex + 1)}</span>
          <span class="face-open">Enlarge ${arrowIcon(11)}</span>
        </button>
        <div class="face-body">
          <div class="face-head">
            <h3>${face.name}</h3>
            <span class="face-cat">${face.categoryLabel}</span>
          </div>
          <p class="face-desc">${face.desc}</p>
          <div class="tag-row">${tags}</div>
          <div class="face-foot">
            <a class="source-link" href="${REPO}/blob/main/scripts/${face.script}" target="_blank" rel="noopener">
              ${arrowIcon(13)}
              ${face.script}
            </a>
            <span class="face-size">64×64 · GIF</span>
          </div>
        </div>
      </article>`;
  }

  function renderCards() {
    if (!facesGrid) return;
    const visible = FACES.filter(
      (face) => activeFilter === "all" || face.category === activeFilter
    );

    if (!visible.length) {
      facesGrid.innerHTML = `<p class="faces-empty">No clockfaces in this category yet.</p>`;
      return;
    }

    facesGrid.innerHTML = visible.map(cardMarkup).join("");
  }

  if (filterBar) {
    filterBar.addEventListener("click", (event) => {
      const button = event.target.closest("[data-filter]");
      if (!button || button.dataset.filter === activeFilter) return;
      activeFilter = button.dataset.filter;
      renderFilters();
      renderCards();
    });
  }

  if (facesGrid) {
    facesGrid.addEventListener("click", (event) => {
      const trigger = event.target.closest("[data-open]");
      if (!trigger) return;
      openLightbox(trigger.dataset.open);
    });
  }

  renderFilters();
  renderCards();

  /* ---------------- Lightbox ---------------- */

  const lightbox = document.getElementById("lightbox");
  const lightboxPanel = document.getElementById("lightbox-panel");
  const lbGif = document.getElementById("lb-gif");
  const lbEyebrow = document.getElementById("lb-eyebrow");
  const lbTitle = document.getElementById("lb-title");
  const lbDesc = document.getElementById("lb-desc");
  const lbTags = document.getElementById("lb-tags");
  const lbScript = document.getElementById("lb-script");
  const lbScriptLabel = document.getElementById("lb-script-label");
  const lbSource = document.getElementById("lb-source");
  const lbCounter = document.getElementById("lb-counter");
  const lbPrev = document.getElementById("lb-prev");
  const lbNext = document.getElementById("lb-next");
  const lbClose = lightbox ? lightbox.querySelector(".lb-close") : null;
  const lbCanvas = document.getElementById("lb-canvas");
  const lbLiveBadge = document.getElementById("lb-live-badge");
  const lbLiveLabel = document.getElementById("lb-live-label");

  /* ---------------- Live Berry preview ---------------- */

  const LIVE_FRAME_MS = 33;
  const liveRgb5 = new Uint8Array(32);
  const liveRgb6 = new Uint8Array(64);
  for (let i = 0; i < 32; i++) liveRgb5[i] = Math.floor((i * 255) / 31);
  for (let i = 0; i < 64; i++) liveRgb6[i] = Math.floor((i * 255) / 63);

  let berryRuntimePromise = null;
  const scriptCache = new Map();

  let liveToken = 0;
  let liveRaf = 0;

  function getBerryRuntime() {
    if (!berryRuntimePromise) {
      berryRuntimePromise = import("./berry-runtime.js")
        .then((mod) => mod.default())
        .catch((err) => {
          berryRuntimePromise = null;
          throw err;
        });
    }
    return berryRuntimePromise;
  }

  function getFaceScript(face) {
    if (!scriptCache.has(face.script)) {
      const request = fetch(`${RAW_SCRIPTS}${encodeURIComponent(face.script)}`)
        .then((res) => {
          if (!res.ok) throw new Error(`HTTP ${res.status} fetching ${face.script}`);
          return res.text();
        })
        .catch((err) => {
          scriptCache.delete(face.script);
          throw err;
        });
      scriptCache.set(face.script, request);
    }
    return scriptCache.get(face.script);
  }

  function setLiveBadge(state, label) {
    if (!lbLiveBadge) return;
    lbLiveBadge.hidden = false;
    lbLiveBadge.classList.toggle("is-live", state === "live");
    if (lbLiveLabel) lbLiveLabel.textContent = label;
  }

  function stopLivePreview() {
    liveToken += 1;
    if (liveRaf) {
      cancelAnimationFrame(liveRaf);
      liveRaf = 0;
    }
  }

  function applyLiveTime(runtime, nowMs) {
    const now = new Date();
    runtime.ccall(
      "cw_set_time",
      null,
      ["number", "number", "number", "number", "number", "number", "number", "number"],
      [
        now.getHours(),
        now.getMinutes(),
        now.getSeconds(),
        now.getDate(),
        now.getMonth() + 1,
        now.getDay(),
        1,
        nowMs,
      ]
    );
  }

  function drawFramebuffer(runtime, pointer, ctx, image) {
    const fb = new Uint16Array(runtime.HEAPU16.buffer, pointer, 64 * 64);
    const data = image.data;
    let out = 0;
    for (let i = 0; i < 4096; i++) {
      const c = fb[i];
      data[out++] = liveRgb5[(c >> 11) & 0x1f];
      data[out++] = liveRgb6[(c >> 5) & 0x3f];
      data[out++] = liveRgb5[c & 0x1f];
      data[out++] = 255;
    }
    ctx.putImageData(image, 0, 0);
  }

  function showLiveFallback(token, error) {
    if (token !== liveToken) return;
    console.warn("Live preview unavailable, showing GIF fallback:", error);
    stopLivePreview();
    if (lbCanvas) lbCanvas.hidden = true;
    if (lbLiveBadge) lbLiveBadge.hidden = true;
  }

  function startLivePreview(face) {
    stopLivePreview();
    const token = liveToken;
    const canvas = lbCanvas;
    if (!canvas) return;

    canvas.hidden = true;
    setLiveBadge("loading", "Loading live preview");

    (async () => {
      try {
        const [runtime, source] = await Promise.all([getBerryRuntime(), getFaceScript(face)]);
        if (token !== liveToken) return;

        const ctx = canvas.getContext("2d", { alpha: false });
        if (!ctx) throw new Error("2D canvas unavailable");

        applyLiveTime(runtime, performance.now());
        const loadError = runtime.ccall("cw_load", "number", ["string"], [source]);
        if (loadError !== 0) {
          throw new Error(runtime.ccall("cw_error", "string", [], []) || "script failed to load");
        }

        const pointer = runtime._cw_fb();
        const image = ctx.createImageData(64, 64);
        canvas.setAttribute("aria-label", `${face.name} live Berry preview`);

        const draw = () => {
          if (token !== liveToken) return;
          applyLiveTime(runtime, performance.now());
          const updateError = runtime.ccall("cw_update", "number", [], []);
          if (updateError !== 0) {
            showLiveFallback(
              token,
              runtime.ccall("cw_error", "string", [], []) || "script update failed"
            );
            return;
          }
          drawFramebuffer(runtime, pointer, ctx, image);
        };

        draw();
        if (token !== liveToken) return;

        canvas.hidden = false;
        setLiveBadge("live", "Live Berry VM");

        let lastDraw = performance.now();
        const tick = (now) => {
          if (token !== liveToken) return;
          liveRaf = requestAnimationFrame(tick);
          if (now - lastDraw < LIVE_FRAME_MS) return;
          lastDraw = now;
          draw();
        };
        liveRaf = requestAnimationFrame(tick);
      } catch (err) {
        showLiveFallback(token, err);
      }
    })();
  }

  let lbIndex = 0;
  let lastFocused = null;

  function renderLightbox(index) {
    const face = FACES[index];
    lbIndex = (index + FACES.length) % FACES.length;
    const current = FACES[lbIndex];

    if (lightboxPanel) lightboxPanel.style.setProperty("--lb-accent", current.accent);
    if (lbGif) {
      lbGif.src = current.gif;
      lbGif.alt = `${current.name} clockface preview`;
    }
    if (lbEyebrow) lbEyebrow.textContent = `CLOCKFACE ${pad(lbIndex + 1)} / ${pad(FACES.length)}`;
    if (lbTitle) lbTitle.textContent = current.name;
    if (lbDesc) lbDesc.textContent = current.desc;
    if (lbTags) {
      lbTags.innerHTML = current.tags.map((tag) => `<span class="tag">${tag}</span>`).join("");
    }
    if (lbScript) {
      lbScript.href = `${REPO}/blob/main/scripts/${current.script}`;
    }
    if (lbScriptLabel) {
      lbScriptLabel.textContent = `View ${current.script}`;
    }
    if (lbSource) {
      lbSource.href = current.gif;
      lbSource.setAttribute("download", current.gif);
    }
    if (lbCounter) lbCounter.textContent = `${pad(lbIndex + 1)} / ${pad(FACES.length)}`;
    startLivePreview(current);
  }

  function openLightbox(id) {
    const index = FACES.findIndex((face) => face.id === id);
    if (index < 0 || !lightbox) return;
    lastFocused = document.activeElement;
    renderLightbox(index);
    lightbox.hidden = false;
    document.body.classList.add("no-scroll");
    if (lbClose) lbClose.focus();
  }

  function closeLightbox() {
    if (!lightbox || lightbox.hidden) return;
    stopLivePreview();
    if (lbCanvas) lbCanvas.hidden = true;
    if (lbLiveBadge) lbLiveBadge.hidden = true;
    lightbox.hidden = true;
    document.body.classList.remove("no-scroll");
    if (lastFocused && typeof lastFocused.focus === "function") {
      lastFocused.focus();
    }
  }

  function stepLightbox(delta) {
    renderLightbox(lbIndex + delta);
  }

  if (lightbox) {
    lightbox.addEventListener("click", (event) => {
      if (event.target.closest("[data-close]")) {
        closeLightbox();
      }
    });

    if (lbPrev) lbPrev.addEventListener("click", () => stepLightbox(-1));
    if (lbNext) lbNext.addEventListener("click", () => stepLightbox(1));

    document.addEventListener("keydown", (event) => {
      if (lightbox.hidden) return;

      if (event.key === "Escape") {
        closeLightbox();
        return;
      }

      if (event.key === "ArrowLeft") {
        event.preventDefault();
        stepLightbox(-1);
        return;
      }

      if (event.key === "ArrowRight") {
        event.preventDefault();
        stepLightbox(1);
        return;
      }

      if (event.key === "Tab" && lightboxPanel) {
        const focusables = Array.from(
          lightboxPanel.querySelectorAll(
            'a[href], button:not([disabled]), [tabindex]:not([tabindex="-1"])'
          )
        ).filter((el) => el.offsetParent !== null);

        if (!focusables.length) return;

        const first = focusables[0];
        const last = focusables[focusables.length - 1];

        if (event.shiftKey && document.activeElement === first) {
          event.preventDefault();
          last.focus();
        } else if (!event.shiftKey && document.activeElement === last) {
          event.preventDefault();
          first.focus();
        }
      }
    });
  }

  /* ---------------- Reveal on scroll ---------------- */

  const revealNodes = document.querySelectorAll("[data-reveal]");

  if ("IntersectionObserver" in window && revealNodes.length) {
    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("in");
            observer.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.12, rootMargin: "0px 0px -40px 0px" }
    );

    revealNodes.forEach((node) => observer.observe(node));
  } else {
    revealNodes.forEach((node) => node.classList.add("in"));
  }
})();
