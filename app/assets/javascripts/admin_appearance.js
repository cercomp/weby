(function () {
  "use strict";

  var KEYS = {
    mode: "weby_admin_mode",
    theme: "weby_admin_theme",
    width: "weby_admin_width",
    widthPx: "weby_admin_width_px",
    sidebar: "weby_admin_sidebar",
    sidebarPx: "weby_admin_sidebar_px"
  };

  var SIDEBAR_MIN = 76;
  var SIDEBAR_MAX = 380;
  var SIDEBAR_DEFAULT_PX = 240;
  var SIDEBAR_COMPACT_THRESHOLD = 140;

  var DEFAULTS = {
    mode: "light",
    theme: "cercomp",
    width: "wide",
    widthPx: 1440,
    sidebar: "expanded"
  };

  var ALLOWED = {
    mode: ["light", "dark", "auto"],
    theme: ["cercomp", "ocean", "emerald", "slate"],
    width: ["boxed", "wide", "fluid", "custom"],
    sidebar: ["expanded", "icons", "collapsed"]
  };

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
    root.setAttribute("data-weby-mode", state.mode);
    root.setAttribute("data-weby-effective-mode", resolveEffectiveMode(state.mode));
    root.setAttribute("data-weby-theme", state.theme);
    root.setAttribute("data-weby-width", state.width);
    root.style.setProperty("--weby-custom-width", state.widthPx + "px");
    root.setAttribute("data-weby-sidebar", state.sidebar);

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
    return {
      mode: sanitize("mode", safeGet(KEYS.mode, DEFAULTS.mode)),
      theme: sanitize("theme", safeGet(KEYS.theme, DEFAULTS.theme)),
      width: sanitize("width", safeGet(KEYS.width, DEFAULTS.width)),
      widthPx: clampWidthPx(safeGet(KEYS.widthPx, DEFAULTS.widthPx)),
      sidebar: sanitize("sidebar", safeGet(KEYS.sidebar, DEFAULTS.sidebar))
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

    function setOpen(open) {
      panel.hidden = !open;
      trigger.setAttribute("aria-expanded", open ? "true" : "false");
    }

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
          width: DEFAULTS.width,
          widthPx: DEFAULTS.widthPx,
          sidebar: DEFAULTS.sidebar
        };
        safeSet(KEYS.mode, state.mode);
        safeSet(KEYS.theme, state.theme);
        safeSet(KEYS.width, state.width);
        safeSet(KEYS.widthPx, String(state.widthPx));
        safeSet(KEYS.sidebar, state.sidebar);
        clearSidebarWidth();
        applyState(state);
      }
    });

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
