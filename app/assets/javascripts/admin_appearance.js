(function () {
  "use strict";

  var KEYS = {
    mode: "weby_admin_mode",
    theme: "weby_admin_theme",
    preset: "weby_admin_preset",
    width: "weby_admin_width",
    widthPx: "weby_admin_width_px",
    sidebar: "weby_admin_sidebar",
    sidebarPx: "weby_admin_sidebar_px",
    customPrimary: "weby_admin_custom_primary",
    customAccent: "weby_admin_custom_accent",
    customSidebar: "weby_admin_custom_sidebar"
  };

  var SIDEBAR_MIN = 76;
  var SIDEBAR_MAX = 380;
  var SIDEBAR_DEFAULT_PX = 240;
  var SIDEBAR_COMPACT_THRESHOLD = 140;

  var PRESETS = {
    cerrado:   { label: "Cerrado",   primary: "#047857", accent: "#d97706", sidebar: "#0b2922" },
    ocean:     { label: "Oceano",    primary: "#1d4ed8", accent: "#06b6d4", sidebar: "#0f172a" },
    ametista:  { label: "Ametista",  primary: "#7c3aed", accent: "#ec4899", sidebar: "#1e1b4b" },
    terracota: { label: "Terracota", primary: "#c2410c", accent: "#f59e0b", sidebar: "#2c1610" },
    cafe:      { label: "Café",      primary: "#78350f", accent: "#b45309", sidebar: "#1f1510" },
    petroleo:  { label: "Petróleo",  primary: "#0f766e", accent: "#22d3ee", sidebar: "#0c2629" },
    framboesa: { label: "Framboesa", primary: "#be185d", accent: "#f472b6", sidebar: "#1f2430" },
    areia:     { label: "Areia",     primary: "#92400e", accent: "#0d9488", sidebar: "#f5efe6" }
  };

  var DEFAULT_CUSTOM_COLORS = {
    primary: "#6d28d9",
    accent: "#0891b2",
    sidebar: "#1e1b4b"
  };

  var DEFAULTS = {
    mode: "light",
    theme: "weby",
    preset: "cerrado",
    width: "wide",
    widthPx: 1440,
    sidebar: "expanded"
  };

  var ALLOWED = {
    mode: ["light", "dark", "auto"],
    theme: ["weby", "preset", "slate", "custom"],
    preset: ["cerrado", "ocean", "ametista", "terracota", "cafe", "petroleo", "framboesa", "areia"],
    width: ["boxed", "wide", "fluid", "custom"],
    sidebar: ["expanded", "icons", "collapsed"]
  };

  var CUSTOM_VAR_NAMES = [
    "--weby-primary",
    "--weby-primary-deep",
    "--weby-teal",
    "--weby-sidebar-bg",
    "--weby-sidebar-border",
    "--weby-sidebar-ink",
    "--weby-sidebar-muted",
    "--weby-sidebar-hover",
    "--weby-sidebar-active-bg",
    "--weby-sidebar-accent",
    "--weby-sidebar-icon-active",
    "--weby-header-accent"
  ];

  function sanitizeHex(raw, fallback) {
    return typeof raw === "string" && /^#[0-9a-f]{6}$/i.test(raw) ? raw.toLowerCase() : fallback;
  }

  function hexToRgb(hex) {
    var clean = hex.replace("#", "");
    return {
      r: parseInt(clean.substring(0, 2), 16),
      g: parseInt(clean.substring(2, 4), 16),
      b: parseInt(clean.substring(4, 6), 16)
    };
  }

  function rgbToHex(r, g, b) {
    function toHex(n) {
      var clamped = Math.max(0, Math.min(255, Math.round(n)));
      var s = clamped.toString(16);
      return s.length === 1 ? "0" + s : s;
    }
    return "#" + toHex(r) + toHex(g) + toHex(b);
  }

  function shiftHex(hex, amount) {
    var rgb = hexToRgb(hex);
    if (amount >= 0) {
      return rgbToHex(
        rgb.r + (255 - rgb.r) * amount,
        rgb.g + (255 - rgb.g) * amount,
        rgb.b + (255 - rgb.b) * amount
      );
    }
    var f = 1 + amount;
    return rgbToHex(rgb.r * f, rgb.g * f, rgb.b * f);
  }

  function hexToRgba(hex, alpha) {
    var rgb = hexToRgb(hex);
    return "rgba(" + rgb.r + ", " + rgb.g + ", " + rgb.b + ", " + alpha + ")";
  }

  function isLightHex(hex) {
    var rgb = hexToRgb(hex);
    var lum = (0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b) / 255;
    return lum > 0.6;
  }

  function clearCustomThemeVars(root) {
    for (var i = 0; i < CUSTOM_VAR_NAMES.length; i++) {
      root.style.removeProperty(CUSTOM_VAR_NAMES[i]);
    }
  }

  function applyDynamicPalette(colors, effectiveMode) {
    var root = document.documentElement;
    var primary = sanitizeHex(colors.primary, DEFAULT_CUSTOM_COLORS.primary);
    var accent = sanitizeHex(colors.accent, DEFAULT_CUSTOM_COLORS.accent);
    var sidebar = sanitizeHex(colors.sidebar, DEFAULT_CUSTOM_COLORS.sidebar);

    var isDark = effectiveMode === "dark";
    var lightSidebar = isLightHex(sidebar) && !isDark;
    var effectiveSidebar = isLightHex(sidebar) && isDark ? "#171c26" : sidebar;
    var primaryEffective = isDark ? shiftHex(primary, 0.35) : primary;
    var primaryDeep = isDark ? shiftHex(primary, 0.55) : shiftHex(primary, -0.25);
    var accentEffective = isDark ? shiftHex(accent, 0.3) : accent;
    var sidebarEnd = lightSidebar ? shiftHex(effectiveSidebar, -0.04) : shiftHex(effectiveSidebar, 0.14);

    root.style.setProperty("--weby-primary", primaryEffective);
    root.style.setProperty("--weby-primary-deep", primaryDeep);
    root.style.setProperty("--weby-teal", accentEffective);
    root.style.setProperty("--weby-sidebar-bg", "linear-gradient(160deg, " + effectiveSidebar + " 0%, " + sidebarEnd + " 100%)");
    root.style.setProperty("--weby-header-accent", "linear-gradient(90deg, " + primary + ", " + accent + ")");

    if (lightSidebar) {
      root.style.setProperty("--weby-sidebar-border", "rgba(15, 23, 42, 0.12)");
      root.style.setProperty("--weby-sidebar-ink", "#1e293b");
      root.style.setProperty("--weby-sidebar-muted", "#64748b");
      root.style.setProperty("--weby-sidebar-hover", "rgba(15, 23, 42, 0.06)");
      root.style.setProperty("--weby-sidebar-active-bg", hexToRgba(accent, 0.16));
      root.style.setProperty("--weby-sidebar-accent", primary);
      root.style.setProperty("--weby-sidebar-icon-active", primaryDeep);
    } else {
      root.style.setProperty("--weby-sidebar-border", "rgba(255, 255, 255, 0.1)");
      root.style.setProperty("--weby-sidebar-ink", "#e7eef8");
      root.style.setProperty("--weby-sidebar-muted", "#9eb2ce");
      root.style.setProperty("--weby-sidebar-hover", "rgba(255, 255, 255, 0.09)");
      root.style.setProperty("--weby-sidebar-active-bg", hexToRgba(accent, 0.24));
      root.style.setProperty("--weby-sidebar-accent", shiftHex(accent, 0.28));
      root.style.setProperty("--weby-sidebar-icon-active", shiftHex(accent, 0.45));
    }
  }

  function applyCustomColors(state, effectiveMode) {
    var root = document.documentElement;
    var colors = state.customColors || DEFAULT_CUSTOM_COLORS;
    var primary = sanitizeHex(colors.primary, DEFAULT_CUSTOM_COLORS.primary);
    var accent = sanitizeHex(colors.accent, DEFAULT_CUSTOM_COLORS.accent);
    var sidebar = sanitizeHex(colors.sidebar, DEFAULT_CUSTOM_COLORS.sidebar);

    root.style.setProperty("--weby-custom-primary", primary);
    root.style.setProperty("--weby-custom-accent", accent);
    root.style.setProperty("--weby-custom-sidebar", sidebar);

    var presetPalette = PRESETS[state.preset] || PRESETS[DEFAULTS.preset];
    root.style.setProperty("--weby-preset-primary", presetPalette.primary);
    root.style.setProperty("--weby-preset-accent", presetPalette.accent);

    var presetSection = document.getElementById("weby-preset-picker");
    if (presetSection) {
      presetSection.hidden = state.theme !== "preset";
    }
    var presetSelect = document.getElementById("weby-preset-select");
    if (presetSelect && presetSelect.value !== state.preset) {
      presetSelect.value = state.preset;
    }

    var panelSection = document.getElementById("weby-custom-colors");
    if (panelSection) {
      panelSection.hidden = state.theme !== "custom";
    }

    var map = { primary: primary, accent: accent, sidebar: sidebar };
    for (var key in map) {
      var input = document.getElementById("weby-color-" + key);
      if (input && input.value.toLowerCase() !== map[key]) input.value = map[key];
      var hexEl = document.getElementById("weby-color-" + key + "-hex");
      if (hexEl) hexEl.textContent = map[key];
    }

    if (state.theme === "custom") {
      applyDynamicPalette({ primary: primary, accent: accent, sidebar: sidebar }, effectiveMode);
    } else if (state.theme === "preset") {
      applyDynamicPalette(presetPalette, effectiveMode);
    } else {
      clearCustomThemeVars(root);
    }
  }

  var SIDEBAR_CYCLE = {
    expanded: "icons",
    icons: "collapsed",
    collapsed: "expanded"
  };

  var SIDEBAR_LABELS = {
    expanded: "Alternar para somente ícones (Alt+B)",
    icons: "Ocultar menu lateral (Alt+B)",
    collapsed: "Expandir menu lateral (Alt+B)"
  };

  function safeGet(key, fallback) {
    try {
      var val = window.localStorage.getItem(key);
      return val || fallback;
    } catch (e) {
      return fallback;
    }
  }

  function safeSet(key, val) {
    try {
      window.localStorage.setItem(key, val);
    } catch (e) {}
  }

  function sanitize(kind, value) {
    return ALLOWED[kind].indexOf(value) !== -1 ? value : DEFAULTS[kind];
  }

  function resolveEffectiveMode(mode) {
    if (mode === "auto") {
      return window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches
        ? "dark"
        : "light";
    }
    return mode;
  }

  function applyState(state) {
    var root = document.documentElement;
    var effectiveMode = resolveEffectiveMode(state.mode);
    var modeChanged = root.getAttribute("data-weby-effective-mode") !== effectiveMode ||
                      root.getAttribute("data-weby-theme") !== state.theme;
    if (modeChanged) {
      root.classList.add("weby-no-transitions");
    }
    root.setAttribute("data-weby-mode", state.mode);
    root.setAttribute("data-weby-effective-mode", effectiveMode);
    root.setAttribute("data-weby-theme", state.theme);
    root.setAttribute("data-weby-width", state.width);
    root.style.setProperty("--weby-custom-width", state.widthPx + "px");
    root.setAttribute("data-weby-sidebar", state.sidebar);
    applyCustomColors(state, effectiveMode);
    if (modeChanged) {
      // Force style flush then restore transitions on next frame
      void root.offsetWidth;
      requestAnimationFrame(function () {
        requestAnimationFrame(function () {
          root.classList.remove("weby-no-transitions");
        });
      });
    }

    var widthVal = document.getElementById("weby-width-value");
    if (widthVal) {
      widthVal.textContent =
        state.width === "fluid"
          ? "100%"
          : state.width === "boxed"
            ? "1200px"
            : state.width === "wide"
              ? "1440px"
              : state.widthPx + "px";
    }

    var widthSlider = document.getElementById("weby-width-slider");
    if (widthSlider && state.width !== "fluid") {
      widthSlider.value =
        state.width === "boxed"
          ? 1200
          : state.width === "wide"
            ? 1440
            : state.widthPx;
    }

    var buttons = document.querySelectorAll("[data-weby-pref]");
    for (var i = 0; i < buttons.length; i++) {
      var btn = buttons[i];
      var pref = btn.getAttribute("data-weby-pref");
      var val = btn.getAttribute("data-weby-value");
      btn.setAttribute("aria-pressed", state[pref] === val ? "true" : "false");
    }

    var sidebarToggle = document.getElementById("weby-sidebar-collapse-btn");
    if (sidebarToggle) {
      var label = SIDEBAR_LABELS[state.sidebar] || SIDEBAR_LABELS.expanded;
      sidebarToggle.setAttribute("aria-pressed", state.sidebar !== "expanded" ? "true" : "false");
      sidebarToggle.setAttribute("title", label);
      sidebarToggle.setAttribute("aria-label", label);
    }

    var modeQuickBtn = document.getElementById("weby-quick-mode-btn");
    if (modeQuickBtn) {
      var isDark = resolveEffectiveMode(state.mode) === "dark";
      var icon = modeQuickBtn.querySelector("i");
      if (icon) {
        icon.className = isDark ? "fa fa-sun-o" : "fa fa-moon-o";
      }
      modeQuickBtn.setAttribute(
        "title",
        isDark ? "Mudar para modo claro" : "Mudar para modo escuro"
      );
      modeQuickBtn.setAttribute(
        "aria-label",
        isDark ? "Mudar para modo claro" : "Mudar para modo escuro"
      );
    }
  }

  function clampWidthPx(raw) {
    var n = parseInt(raw, 10);
    if (isNaN(n)) return DEFAULTS.widthPx;
    return Math.min(2200, Math.max(1000, n));
  }

  function loadState() {
    var savedTheme = safeGet(KEYS.theme, DEFAULTS.theme);
    var savedPreset = safeGet(KEYS.preset, DEFAULTS.preset);
    if (savedTheme === "cercomp") {
      savedTheme = "weby";
      safeSet(KEYS.theme, "weby");
    } else if (savedTheme === "ocean") {
      savedTheme = "preset";
      savedPreset = "ocean";
      safeSet(KEYS.theme, "preset");
      safeSet(KEYS.preset, "ocean");
    } else if (savedTheme === "emerald") {
      savedTheme = "preset";
      savedPreset = "cerrado";
      safeSet(KEYS.theme, "preset");
      safeSet(KEYS.preset, "cerrado");
    }
    return {
      mode: sanitize("mode", safeGet(KEYS.mode, DEFAULTS.mode)),
      theme: sanitize("theme", savedTheme),
      preset: sanitize("preset", savedPreset),
      width: sanitize("width", safeGet(KEYS.width, DEFAULTS.width)),
      widthPx: clampWidthPx(safeGet(KEYS.widthPx, DEFAULTS.widthPx)),
      sidebar: sanitize("sidebar", safeGet(KEYS.sidebar, DEFAULTS.sidebar)),
      customColors: {
        primary: sanitizeHex(safeGet(KEYS.customPrimary, DEFAULT_CUSTOM_COLORS.primary), DEFAULT_CUSTOM_COLORS.primary),
        accent: sanitizeHex(safeGet(KEYS.customAccent, DEFAULT_CUSTOM_COLORS.accent), DEFAULT_CUSTOM_COLORS.accent),
        sidebar: sanitizeHex(safeGet(KEYS.customSidebar, DEFAULT_CUSTOM_COLORS.sidebar), DEFAULT_CUSTOM_COLORS.sidebar)
      }
    };
  }

  function ensureSidebarTooltips() {
    var links = document.querySelectorAll("#menu-admin .ufg-nav-list > li > a");
    for (var i = 0; i < links.length; i++) {
      var link = links[i];
      var text = (link.textContent || "").replace(/\s+/g, " ").trim();
      if (!text) continue;
      if (!link.getAttribute("title")) link.setAttribute("title", text);
      if (!link.getAttribute("aria-label")) link.setAttribute("aria-label", text);
    }
  }

  function clampSidebarPx(raw) {
    var n = parseInt(raw, 10);
    if (isNaN(n)) return SIDEBAR_DEFAULT_PX;
    return Math.min(SIDEBAR_MAX, Math.max(SIDEBAR_MIN, n));
  }

  function applySidebarWidth(px, persist) {
    var root = document.documentElement;
    var clamped = clampSidebarPx(px);
    root.style.setProperty("--weby-sidebar-width", clamped + "px");
    root.setAttribute("data-weby-sidebar-resized", "true");
    if (clamped < SIDEBAR_COMPACT_THRESHOLD) {
      root.setAttribute("data-weby-sidebar-compact", "true");
    } else {
      root.removeAttribute("data-weby-sidebar-compact");
    }
    var resizer = document.getElementById("weby-sidebar-resizer");
    if (resizer) resizer.setAttribute("aria-valuenow", String(clamped));
    if (persist) safeSet(KEYS.sidebarPx, String(clamped));
    return clamped;
  }

  function clearSidebarWidth() {
    var root = document.documentElement;
    root.style.removeProperty("--weby-sidebar-width");
    root.removeAttribute("data-weby-sidebar-resized");
    root.removeAttribute("data-weby-sidebar-compact");
    try { window.localStorage.removeItem(KEYS.sidebarPx); } catch (e) {}
  }

  function initSidebarResizer(state) {
    var resizer = document.getElementById("weby-sidebar-resizer");
    var sidebar = resizer && resizer.parentElement;
    if (!resizer || !sidebar) return;

    var savedPx = safeGet(KEYS.sidebarPx, null);
    if (savedPx) {
      applySidebarWidth(savedPx, false);
    }

    var dragging = false;
    var startX = 0;
    var startWidth = SIDEBAR_DEFAULT_PX;

    function stopDrag(pointerId) {
      if (!dragging) return;
      dragging = false;
      resizer.classList.remove("is-dragging");
      document.documentElement.classList.remove("weby-is-resizing-sidebar");
      if (pointerId !== undefined && resizer.releasePointerCapture) {
        try { resizer.releasePointerCapture(pointerId); } catch (e) {}
      }
    }

    resizer.addEventListener("pointerdown", function (e) {
      if (e.button !== 0 && e.pointerType === "mouse") return;
      e.preventDefault();
      dragging = true;
      startX = e.clientX;
      startWidth = sidebar.getBoundingClientRect().width || SIDEBAR_DEFAULT_PX;
      if (state.sidebar !== "expanded") {
        state.sidebar = "expanded";
        safeSet(KEYS.sidebar, "expanded");
        applyState(state);
      }
      resizer.classList.add("is-dragging");
      document.documentElement.classList.add("weby-is-resizing-sidebar");
      if (resizer.setPointerCapture) {
        try { resizer.setPointerCapture(e.pointerId); } catch (err) {}
      }
    });

    resizer.addEventListener("pointermove", function (e) {
      if (!dragging) return;
      var next = startWidth + (e.clientX - startX);
      applySidebarWidth(next, true);
    });

    resizer.addEventListener("pointerup", function (e) { stopDrag(e.pointerId); });
    resizer.addEventListener("pointercancel", function (e) { stopDrag(e.pointerId); });
    resizer.addEventListener("lostpointercapture", function () { stopDrag(); });
    window.addEventListener("blur", function () { stopDrag(); });

    resizer.addEventListener("dblclick", function () {
      state.sidebar = "expanded";
      safeSet(KEYS.sidebar, "expanded");
      clearSidebarWidth();
      applyState(state);
    });

    resizer.addEventListener("keydown", function (e) {
      var current = sidebar.getBoundingClientRect().width || SIDEBAR_DEFAULT_PX;
      if (e.key === "ArrowLeft") {
        e.preventDefault();
        state.sidebar = "expanded";
        safeSet(KEYS.sidebar, "expanded");
        applyState(state);
        applySidebarWidth(current - 12, true);
      } else if (e.key === "ArrowRight") {
        e.preventDefault();
        state.sidebar = "expanded";
        safeSet(KEYS.sidebar, "expanded");
        applyState(state);
        applySidebarWidth(current + 12, true);
      } else if (e.key === "Home") {
        e.preventDefault();
        applySidebarWidth(SIDEBAR_MIN, true);
      } else if (e.key === "End") {
        e.preventDefault();
        applySidebarWidth(SIDEBAR_MAX, true);
      }
    });
  }

  function initHeaderVisibilityObserver() {
    var header = document.getElementById("header");
    if (!header) return;
    var root = document.documentElement;

    if ("IntersectionObserver" in window) {
      var observer = new IntersectionObserver(
        function (entries) {
          var isVisible = entries[0] && entries[0].isIntersecting;
          if (isVisible) {
            root.removeAttribute("data-weby-header-hidden");
          } else {
            root.setAttribute("data-weby-header-hidden", "true");
          }
        },
        { threshold: 0 }
      );
      observer.observe(header);
    } else {
      window.addEventListener("scroll", function () {
        var rect = header.getBoundingClientRect();
        if (rect.bottom <= 0) {
          root.setAttribute("data-weby-header-hidden", "true");
        } else {
          root.removeAttribute("data-weby-header-hidden");
        }
      }, { passive: true });
    }
  }

  function init() {
    var trigger = document.getElementById("weby-appearance-trigger");
    var panel = document.getElementById("weby-appearance-panel");
    if (!trigger || !panel) return;

    ensureSidebarTooltips();

    var state = loadState();
    applyState(state);
    initSidebarResizer(state);
    initHeaderVisibilityObserver();

    function pinPanelPosition() {
      if (window.innerWidth < 768) {
        panel.style.top = "";
        panel.style.right = "";
        panel.classList.remove("is-pinned");
        return;
      }
      var rect = trigger.getBoundingClientRect();
      var rightOffset = Math.max(12, Math.round(window.innerWidth - rect.right));
      var topOffset = Math.round(rect.bottom + 10);
      panel.style.top = topOffset + "px";
      panel.style.right = rightOffset + "px";
      panel.classList.add("is-pinned");
    }

    function clearPanelPosition() {
      panel.classList.remove("is-pinned");
      panel.style.top = "";
      panel.style.right = "";
    }

    function setOpen(open) {
      if (open) {
        pinPanelPosition();
      } else {
        clearPanelPosition();
      }
      panel.hidden = !open;
      trigger.setAttribute("aria-expanded", open ? "true" : "false");
    }

    window.addEventListener("resize", function () {
      if (!panel.hidden) {
        pinPanelPosition();
      }
    });

    trigger.addEventListener("click", function (e) {
      e.stopPropagation();
      setOpen(panel.hidden);
    });

    panel.addEventListener("click", function (e) {
      e.stopPropagation();
      var btn = e.target.closest("[data-weby-pref]");
      if (btn) {
        var pref = btn.getAttribute("data-weby-pref");
        var val = sanitize(pref, btn.getAttribute("data-weby-value"));
        state[pref] = val;
        safeSet(KEYS[pref], val);
        if (pref === "width") {
          if (val === "boxed") state.widthPx = 1200;
          if (val === "wide") state.widthPx = 1440;
          safeSet(KEYS.widthPx, String(state.widthPx));
        }
        applyState(state);
        return;
      }

      if (e.target.closest("[data-weby-reset]")) {
        state = {
          mode: DEFAULTS.mode,
          theme: DEFAULTS.theme,
          preset: DEFAULTS.preset,
          width: DEFAULTS.width,
          widthPx: DEFAULTS.widthPx,
          sidebar: DEFAULTS.sidebar,
          customColors: {
            primary: DEFAULT_CUSTOM_COLORS.primary,
            accent: DEFAULT_CUSTOM_COLORS.accent,
            sidebar: DEFAULT_CUSTOM_COLORS.sidebar
          }
        };
        safeSet(KEYS.mode, state.mode);
        safeSet(KEYS.theme, state.theme);
        safeSet(KEYS.preset, state.preset);
        safeSet(KEYS.width, state.width);
        safeSet(KEYS.widthPx, String(state.widthPx));
        safeSet(KEYS.sidebar, state.sidebar);
        safeSet(KEYS.customPrimary, state.customColors.primary);
        safeSet(KEYS.customAccent, state.customColors.accent);
        safeSet(KEYS.customSidebar, state.customColors.sidebar);
        clearSidebarWidth();
        applyState(state);
      }
    });

    var presetSelect = document.getElementById("weby-preset-select");
    if (presetSelect) {
      presetSelect.addEventListener("change", function () {
        state.preset = sanitize("preset", presetSelect.value);
        state.theme = "preset";
        safeSet(KEYS.theme, "preset");
        safeSet(KEYS.preset, state.preset);
        applyState(state);
      });
    }

    var colorInputs = panel.querySelectorAll("[data-weby-custom-color]");
    var COLOR_KEY_MAP = {
      primary: KEYS.customPrimary,
      accent: KEYS.customAccent,
      sidebar: KEYS.customSidebar
    };
    for (var c = 0; c < colorInputs.length; c++) {
      (function (input) {
        var kind = input.getAttribute("data-weby-custom-color");
        var onColorChange = function () {
          var hex = sanitizeHex(input.value, DEFAULT_CUSTOM_COLORS[kind]);
          state.customColors[kind] = hex;
          state.theme = "custom";
          safeSet(KEYS.theme, "custom");
          safeSet(COLOR_KEY_MAP[kind], hex);
          applyState(state);
        };
        input.addEventListener("input", onColorChange);
        input.addEventListener("change", onColorChange);
      })(colorInputs[c]);
    }

    var widthSlider = document.getElementById("weby-width-slider");
    if (widthSlider) {
      var onWidthSlide = function () {
        var px = clampWidthPx(widthSlider.value);
        state.width = "custom";
        state.widthPx = px;
        safeSet(KEYS.width, "custom");
        safeSet(KEYS.widthPx, String(px));
        applyState(state);
      };
      widthSlider.addEventListener("input", onWidthSlide);
      widthSlider.addEventListener("change", onWidthSlide);
    }

    var sidebarToggle = document.getElementById("weby-sidebar-collapse-btn");
    if (sidebarToggle) {
      sidebarToggle.addEventListener("click", function () {
        state.sidebar = SIDEBAR_CYCLE[state.sidebar] || "expanded";
        safeSet(KEYS.sidebar, state.sidebar);
        applyState(state);
      });
    }

    var modeQuickBtn = document.getElementById("weby-quick-mode-btn");
    if (modeQuickBtn) {
      modeQuickBtn.addEventListener("click", function () {
        var effective = resolveEffectiveMode(state.mode);
        state.mode = effective === "dark" ? "light" : "dark";
        safeSet(KEYS.mode, state.mode);
        applyState(state);
      });
    }

    document.addEventListener("click", function () {
      if (!panel.hidden) setOpen(false);
    });

    document.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && !panel.hidden) {
        setOpen(false);
        trigger.focus();
      }
      if (e.altKey && (e.key === "b" || e.key === "B")) {
        var tag = document.activeElement && document.activeElement.tagName;
        if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT") return;
        e.preventDefault();
        state.sidebar = SIDEBAR_CYCLE[state.sidebar] || "expanded";
        safeSet(KEYS.sidebar, state.sidebar);
        applyState(state);
      }
    });

    if (window.matchMedia) {
      var mq = window.matchMedia("(prefers-color-scheme: dark)");
      var onChange = function () {
        if (state.mode === "auto") applyState(state);
      };
      if (mq.addEventListener) mq.addEventListener("change", onChange);
      else if (mq.addListener) mq.addListener(onChange);
    }
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
