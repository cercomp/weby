(function () {
  var trigger = document.getElementById('ch-trigger');
  var backdrop = document.getElementById('ch-backdrop');
  var drawer = document.getElementById('ch-drawer');
  var closeBtn = document.getElementById('ch-close');
  var titleEl = document.getElementById('ch-title');
  var bodyEl = document.getElementById('ch-body');
  var fullLink = document.getElementById('ch-full-link');
  var statusEl = document.getElementById('ch-status');

  if (!trigger || !backdrop || !drawer) return;

  var ctrlPath = trigger.getAttribute('data-controller-path') || '';
  var endpoint = trigger.getAttribute('data-help-endpoint') || '/help/context';
  var cache = null;
  var lastFocused = null;

  function esc(str) {
    return String(str == null ? '' : str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function renderData(data) {
    titleEl.textContent = data.screen_title || 'Ajuda desta tela';
    if (data.help_url) {
      fullLink.setAttribute('href', data.help_url);
    }

    var parts = [];
    if (data.quick_tip) {
      parts.push('<div class="ch-quick-tip"><strong>Dica rápida:</strong> ' + esc(data.quick_tip) + '</div>');
    }

    if (data.fields && data.fields.length) {
      parts.push('<h3 class="ch-section-label">Como preencher os campos</h3>');
      parts.push('<ul class="ch-field-list">');
      data.fields.forEach(function (f) {
        parts.push('<li class="ch-field-item"><strong>' + esc(f.name) + '</strong><span>' + esc(f.help) + '</span></li>');
      });
      parts.push('</ul>');
    }

    if (data.guide) {
      if (data.guide.image_url) {
        parts.push('<div class="ch-preview"><img src="' + esc(data.guide.image_url) + '" alt="Exemplo visual: ' + esc(data.guide.title) + '"></div>');
      }
      if (data.guide.steps && data.guide.steps.length) {
        parts.push('<h3 class="ch-section-label">Passo a passo resumido</h3>');
        parts.push('<ol class="ch-steps">');
        data.guide.steps.slice(0, 4).forEach(function (s) {
          parts.push('<li>' + esc(s) + '</li>');
        });
        parts.push('</ol>');
      }
    }

    if (!parts.length) {
      parts.push('<p>Consulte a Central de Ajuda completa para guias ilustrados e dicas de uso do Weby.</p>');
    }

    bodyEl.innerHTML = parts.join('');
    if (statusEl) statusEl.textContent = 'Ajuda carregada para ' + (data.screen_title || 'esta tela');
  }

  function loadAndRender() {
    if (cache) {
      renderData(cache);
      return;
    }
    bodyEl.innerHTML = '<p class="ch-loading">Carregando orientações desta tela...</p>';
    var url = endpoint + '?controller_path=' + encodeURIComponent(ctrlPath);
    fetch(url, { headers: { Accept: 'application/json' }, credentials: 'same-origin' })
      .then(function (res) { return res.ok ? res.json() : Promise.reject(res.status); })
      .then(function (data) {
        cache = data;
        renderData(data);
      })
      .catch(function () {
        bodyEl.innerHTML = '<p>Não foi possível carregar o resumo agora. Use o botão abaixo para abrir a Central de Ajuda completa.</p>';
        if (statusEl) statusEl.textContent = 'Falha ao carregar ajuda contextual.';
      });
  }

  function openDrawer() {
    lastFocused = document.activeElement;
    backdrop.classList.add('is-open');
    backdrop.removeAttribute('hidden');
    trigger.setAttribute('aria-expanded', 'true');
    loadAndRender();
    setTimeout(function () { closeBtn.focus(); }, 10);
  }

  function closeDrawer() {
    backdrop.classList.remove('is-open');
    backdrop.setAttribute('hidden', '');
    trigger.setAttribute('aria-expanded', 'false');
    if (lastFocused && typeof lastFocused.focus === 'function') {
      lastFocused.focus();
    } else {
      trigger.focus();
    }
  }

  function getFocusable() {
    return drawer.querySelectorAll('a[href], button:not([disabled]), [tabindex]:not([tabindex="-1"])');
  }

  trigger.addEventListener('click', function () {
    if (backdrop.classList.contains('is-open')) closeDrawer();
    else openDrawer();
  });
  closeBtn.addEventListener('click', closeDrawer);
  backdrop.addEventListener('click', function (e) {
    if (e.target === backdrop) closeDrawer();
  });

  document.addEventListener('keydown', function (e) {
    if (e.altKey && (e.key === 'h' || e.key === 'H')) {
      e.preventDefault();
      if (backdrop.classList.contains('is-open')) closeDrawer();
      else openDrawer();
      return;
    }
    if (!backdrop.classList.contains('is-open')) return;
    if (e.key === 'Escape') {
      e.preventDefault();
      closeDrawer();
      return;
    }
    if (e.key === 'Tab') {
      var list = getFocusable();
      if (!list.length) return;
      var first = list[0];
      var last = list[list.length - 1];
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first.focus();
      }
    }
  });
})();
