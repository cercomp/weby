(function () {
  'use strict';

  document.addEventListener('DOMContentLoaded', function () {
    var header = document.querySelector('.hz-header');
    var headerInner = document.querySelector('.hz-header-inner');
    var menuNav = document.querySelector('.hz-header .menu_component');
    var backToTop = document.querySelector('.hz-back-to-top');
    var prefersReducedMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    // 1. Injeta botão hamburger acessível para telas mobile
    if (headerInner && menuNav && !headerInner.querySelector('.hz-menu-toggle')) {
      var toggle = document.createElement('button');
      toggle.type = 'button';
      toggle.className = 'hz-menu-toggle';
      toggle.setAttribute('aria-label', 'Abrir menu de navegação');
      toggle.setAttribute('aria-expanded', 'false');
      if (menuNav.id) {
        toggle.setAttribute('aria-controls', menuNav.id);
      }
      toggle.innerHTML = '<span></span><span></span><span></span>';

      headerInner.insertBefore(toggle, menuNav);

      toggle.addEventListener('click', function () {
        var isOpen = menuNav.classList.toggle('is-open');
        toggle.classList.toggle('is-active', isOpen);
        toggle.setAttribute('aria-expanded', isOpen ? 'true' : 'false');
      });

      document.addEventListener('keydown', function (event) {
        if (event.key === 'Escape' && menuNav.classList.contains('is-open')) {
          menuNav.classList.remove('is-open');
          toggle.classList.remove('is-active');
          toggle.setAttribute('aria-expanded', 'false');
          toggle.focus();
        }
      });
    }

    // 2. Menu de Acessibilidade (âncoras, aumento/diminuição de fonte e alto contraste)
    function focusTarget(selector) {
      var el = document.querySelector(selector);
      if (!el) return;
      if (!el.hasAttribute('tabindex') && el.tagName !== 'A' && el.tagName !== 'INPUT' && el.tagName !== 'BUTTON') {
        el.setAttribute('tabindex', '-1');
      }
      el.scrollIntoView({ behavior: prefersReducedMotion ? 'auto' : 'smooth', block: 'center' });
      try { el.focus({ preventScroll: true }); } catch (e) { el.focus(); }
    }

    var gotoContent = document.querySelector('.menu_accessibility_component .goto-content');
    var gotoMenu = document.querySelector('.menu_accessibility_component .goto-menu');
    var gotoSearch = document.querySelector('.menu_accessibility_component .goto-search');

    if (gotoContent) {
      gotoContent.addEventListener('click', function (e) {
        e.preventDefault();
        focusTarget('#hz-main-content');
      });
    }
    if (gotoMenu) {
      gotoMenu.addEventListener('click', function (e) {
        e.preventDefault();
        focusTarget('.hz-header .menu_component a');
      });
    }
    if (gotoSearch) {
      gotoSearch.addEventListener('click', function (e) {
        e.preventDefault();
        focusTarget('#news-search #search, .hz-aside-col #search, input[type="search"]');
      });
    }

    // Controle de tamanho de fonte (persistido em localStorage)
    var BASE_FONT = 16;
    var MIN_FONT = 13;
    var MAX_FONT = 22;
    var currentFont = parseInt(localStorage.getItem('hz_font_size'), 10) || BASE_FONT;

    function applyFontSize(size) {
      currentFont = Math.min(MAX_FONT, Math.max(MIN_FONT, size));
      document.documentElement.style.fontSize = currentFont + 'px';
      document.body.style.fontSize = currentFont + 'px';
      localStorage.setItem('hz_font_size', String(currentFont));
    }

    if (localStorage.getItem('hz_font_size')) {
      applyFontSize(currentFont);
    }

    var incFont = document.querySelector('.menu_accessibility_component .increase-font');
    var decFont = document.querySelector('.menu_accessibility_component .decrease-font');

    if (incFont) {
      incFont.addEventListener('click', function () {
        applyFontSize(currentFont + 2);
      });
    }
    if (decFont) {
      decFont.addEventListener('click', function () {
        applyFontSize(currentFont - 2);
      });
    }

    // Alto contraste (persistido em localStorage)
    var contrastBtn = document.querySelector('.menu_accessibility_component .toggle-contrast');
    function applyContrast(enabled) {
      document.body.classList.toggle('hz-high-contrast', enabled);
      if (contrastBtn) {
        contrastBtn.setAttribute('aria-pressed', enabled ? 'true' : 'false');
        var altTitle = contrastBtn.getAttribute('data-alt-title');
        if (enabled && altTitle) {
          contrastBtn.setAttribute('data-orig-title', contrastBtn.getAttribute('title') || '');
          contrastBtn.setAttribute('title', altTitle);
        } else if (!enabled && contrastBtn.getAttribute('data-orig-title')) {
          contrastBtn.setAttribute('title', contrastBtn.getAttribute('data-orig-title'));
        }
      }
      localStorage.setItem('hz_high_contrast', enabled ? '1' : '0');
    }

    if (localStorage.getItem('hz_high_contrast') === '1') {
      applyContrast(true);
    }
    if (contrastBtn) {
      contrastBtn.addEventListener('click', function () {
        applyContrast(!document.body.classList.contains('hz-high-contrast'));
      });
    }

    // 3. Correção de "Opções Avançadas" em /news (Bootstrap .hide tem !important e bloqueia fadeToggle)
    var advLink = document.querySelector('.news_list_container .toggle-advanced-search');
    if (advLink) {
      advLink.removeAttribute('onclick');
      advLink.addEventListener('click', function (e) {
        e.preventDefault();
        var panel = document.querySelector('.news_list_container .advanced-search');
        if (!panel) return;
        var isHidden = panel.classList.contains('hide') || window.getComputedStyle(panel).display === 'none';
        if (isHidden) {
          panel.classList.remove('hide');
          panel.style.display = 'flex';
          var defaultRadio = document.getElementById('search_type_1');
          if (defaultRadio) defaultRadio.checked = true;
        } else {
          panel.classList.add('hide');
          panel.style.display = '';
          panel.querySelectorAll('input[type="radio"]').forEach(function (r) { r.checked = false; });
        }
      });
    }

    // 4. Sticky header dinâmico + visibilidade do botão voltar ao topo
    function onScroll() {
      var y = window.pageYOffset || document.documentElement.scrollTop || 0;
      if (header) {
        header.classList.toggle('is-scrolled', y > 24);
      }
      if (backToTop) {
        backToTop.classList.toggle('is-visible', y > 320);
      }
    }

    window.addEventListener('scroll', onScroll, { passive: true });
    onScroll();

    // 5. Scroll suave no botão voltar ao topo
    if (backToTop) {
      backToTop.addEventListener('click', function (event) {
        event.preventDefault();
        window.scrollTo({
          top: 0,
          behavior: prefersReducedMotion ? 'auto' : 'smooth'
        });
      });
    }

    // 6. Revelação suave de cards/seções ao entrar na viewport
    var revealTargets = document.querySelectorAll(
      '.hz-main .front_news_component, .hz-main .event_list_component, .hz-main .news_as_home_component, .hz-feature-card, .hz-sidebar-card'
    );

    if (!prefersReducedMotion && 'IntersectionObserver' in window && revealTargets.length > 0) {
      var observer = new IntersectionObserver(
        function (entries, obs) {
          entries.forEach(function (entry) {
            if (entry.isIntersecting) {
              entry.target.classList.add('is-revealed');
              obs.unobserve(entry.target);
            }
          });
        },
        { threshold: 0.08, rootMargin: '0px 0px -24px 0px' }
      );

      revealTargets.forEach(function (el) {
        el.classList.add('hz-reveal');
        observer.observe(el);
      });
    }
  });
})();
