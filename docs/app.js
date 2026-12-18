(() => {
  "use strict";

  const REPO = "https://github.com/andrempo/clockwise-esphome";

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
