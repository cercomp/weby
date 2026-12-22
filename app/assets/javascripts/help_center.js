(function () {
  var dataEl = document.getElementById('help-center-data');
  if (!dataEl) return;

  var payload = {};
  try {
    payload = JSON.parse(dataEl.textContent || '{}');
  } catch (e) {
    payload = { guides: [], changelog: [], initialGuideId: null };
  }

  var GUIDES = payload.guides || [];
  var CHANGELOG = payload.changelog || [];
  var currentRole = 'all';
  var currentQuery = '';

  var grid = document.getElementById('guides-grid');
  var countEl = document.getElementById('result-count');
  var searchInput = document.getElementById('search-input');
  var drawerBackdrop = document.getElementById('drawer-backdrop');
  var drawerContent = document.getElementById('drawer-content');
  var lightbox = document.getElementById('lightbox');
  var lightboxBody = document.getElementById('lightbox-body');

  function esc(str) {
    return String(str == null ? '' : str)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function roleBadgeClass(role) {
    if (role === 'editor') return 'badge-editor';
    if (role === 'gestor') return 'badge-gestor';
    return 'badge-admin';
  }

  function renderGuides() {
    var q = currentQuery.toLowerCase().trim();
    var items = GUIDES.filter(function (g) {
      var roleOk = currentRole === 'all' || g.role === currentRole;
      var text = (g.title + ' ' + g.summary + ' ' + (g.keywords || '') + ' ' + (g.ext || '')).toLowerCase();
      return roleOk && (!q || text.indexOf(q) >= 0);
    });
    countEl.textContent = items.length + (items.length === 1 ? ' guia encontrado' : ' guias encontrados');
    grid.innerHTML = '';
    if (!items.length) {
      grid.innerHTML = '<div class="empty-state"><strong>Nenhum guia encontrado para "' + esc(currentQuery) + '".</strong><p>Tente outro termo ou clique em um dos atalhos no topo.</p></div>';
      return;
    }
    items.forEach(function (g) {
      var card = document.createElement('button');
      card.type = 'button';
      card.className = 'guide-card';
      card.innerHTML =
        '<div class="card-top">' +
          '<span class="badge ' + roleBadgeClass(g.role) + '">' + esc(g.role_label) + '</span>' +
          '<span class="badge badge-ext">' + esc(g.ext) + '</span>' +
        '</div>' +
        '<h3>' + esc(g.title) + '</h3>' +
        '<p>' + esc(g.summary) + '</p>' +
        '<div class="card-meta">' +
          '<span>' + esc(g.time) + ' · ' + Number(g.views || 0).toLocaleString('pt-BR') + ' acessos</span>' +
          '<span class="card-cta">Abrir guia →</span>' +
        '</div>';
      card.addEventListener('click', function () { openGuide(g.id); });
      grid.appendChild(card);
    });
  }

  function renderSidebar() {
    var rankEl = document.getElementById('top-rank');
    GUIDES.slice().sort(function (a, b) { return (b.views || 0) - (a.views || 0); }).slice(0, 4).forEach(function (g, idx) {
      var div = document.createElement('div');
      div.className = 'rank-item';
      div.innerHTML = '<span class="rank-num">' + (idx + 1) + '</span><div><strong>' + esc(g.title) + '</strong><span>' + Number(g.views || 0).toLocaleString('pt-BR') + ' visualizações</span></div>';
      div.addEventListener('click', function () { openGuide(g.id); });
      rankEl.appendChild(div);
    });

    var clEl = document.getElementById('changelog-list');
    CHANGELOG.forEach(function (c) {
      var div = document.createElement('div');
      div.className = 'changelog-item';
      div.innerHTML = '<span class="changelog-date">' + esc(c.date) + '</span><strong>' + esc(c.title) + '</strong><p>' + esc(c.desc) + '</p>';
      clEl.appendChild(div);
    });
  }

  function openGuide(id) {
    var g = GUIDES.find(function (x) { return x.id === id; });
    if (!g) return;
    var stepsHtml = (g.steps || []).map(function (s, i) {
      return '<li><span class="step-num">' + (i + 1) + '</span><div>' + esc(s) + '</div></li>';
    }).join('');

    var previewHtml = g.image_url
      ? '<div class="mock-shot" id="open-lightbox">' +
          '<img src="' + esc(g.image_url) + '" alt="Exemplo visual: ' + esc(g.title) + '" style="width:100%;height:auto;display:block;border-radius:8px;">' +
          '<div class="mock-caption">Exemplo ilustrativo de preenchimento · clique na imagem para ampliar</div>' +
        '</div>'
      : '<div class="mock-shot" id="open-lightbox">' +
          '<div class="mock-window-bar"><span class="dot" style="background:#ef4444"></span><span class="dot" style="background:#f59e0b"></span><span class="dot" style="background:#10b981"></span> ' + esc(g.mock_url) + '</div>' +
          '<div class="mock-ui">' + esc(g.mock_text) + '</div>' +
          '<div class="mock-caption">Exemplo rápido · clique para ampliar</div>' +
        '</div>';

    drawerContent.innerHTML =
      '<div class="drawer-head">' +
        '<div>' +
          '<span class="badge ' + roleBadgeClass(g.role) + '">' + esc(g.role_label) + '</span> ' +
          '<span class="badge badge-ext">' + esc(g.ext) + '</span>' +
          '<h2>' + esc(g.title) + '</h2>' +
          '<span style="font-size:12.5px;color:var(--ink-soft);">Tempo de leitura: ' + esc(g.time) + '</span>' +
        '</div>' +
        '<button type="button" class="btn" id="drawer-close" aria-label="Fechar guia">Fechar</button>' +
      '</div>' +
      '<div class="drawer-body">' +
        '<p style="margin-top:0;font-size:15px;color:var(--ink-muted);">' + esc(g.summary) + '</p>' +
        previewHtml +
        '<h3 style="margin:18px 0 6px;font-size:15px;">Passo a passo</h3>' +
        '<ol class="step-list">' + stepsHtml + '</ol>' +
        '<div class="tip-box"><strong>Dica prática:</strong> ' + esc(g.tip) + '</div>' +
        '<div class="feedback-box">' +
          '<strong>Este guia ajudou?</strong>' +
          '<div class="feedback-actions">' +
            '<button type="button" class="btn" id="fb-yes">Sim, resolveu</button>' +
            '<button type="button" class="btn" id="fb-no">Ainda tenho dúvida</button>' +
          '</div>' +
          '<div class="feedback-msg" id="fb-msg"></div>' +
        '</div>' +
      '</div>';

    drawerBackdrop.classList.add('open');
    document.getElementById('drawer-close').addEventListener('click', closeDrawer);
    document.getElementById('open-lightbox').addEventListener('click', function () {
      var enlarged = g.image_url
        ? '<img src="' + esc(g.image_url) + '" alt="Exemplo visual ampliado: ' + esc(g.title) + '" style="width:100%;height:auto;display:block;border-radius:8px;">'
        : '<div class="mock-ui" style="padding:28px;font-size:15px;">' + esc(g.mock_text) + '</div>';
      lightboxBody.innerHTML =
        '<div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:12px;">' +
          '<strong>' + esc(g.title) + '</strong>' +
          '<button type="button" class="btn" id="lb-close">Fechar</button>' +
        '</div>' +
        enlarged;
      lightbox.classList.add('open');
      document.getElementById('lb-close').addEventListener('click', function () { lightbox.classList.remove('open'); });
    });
    document.getElementById('fb-yes').addEventListener('click', function () {
      document.getElementById('fb-msg').textContent = 'Obrigado pelo retorno! Fico feliz que tenha ajudado.';
    });
    document.getElementById('fb-no').addEventListener('click', function () {
      document.getElementById('fb-msg').textContent = 'Entre em contato com a equipe do Cercomp/UFG informando o título deste guia.';
    });
  }

  function closeDrawer() { drawerBackdrop.classList.remove('open'); }
  drawerBackdrop.addEventListener('click', function (e) { if (e.target === drawerBackdrop) closeDrawer(); });
  lightbox.addEventListener('click', function (e) { if (e.target === lightbox) lightbox.classList.remove('open'); });

  searchInput.addEventListener('input', function () { currentQuery = searchInput.value; renderGuides(); });
  document.querySelectorAll('.chip').forEach(function (btn) {
    btn.addEventListener('click', function () {
      searchInput.value = btn.getAttribute('data-q');
      currentQuery = searchInput.value;
      renderGuides();
    });
  });

  document.querySelectorAll('.role-tab').forEach(function (tab) {
    tab.addEventListener('click', function () {
      document.querySelectorAll('.role-tab').forEach(function (t) { t.classList.remove('active'); });
      tab.classList.add('active');
      currentRole = tab.getAttribute('data-role');
      renderGuides();
    });
  });

  var themeBtn = document.getElementById('theme-toggle');
  function setTheme(t) {
    document.documentElement.setAttribute('data-theme', t);
    themeBtn.textContent = t === 'dark' ? 'Tema claro' : 'Tema escuro';
    try { localStorage.setItem('weby_help_theme', t); } catch (e) {}
  }
  var saved = 'light';
  try { saved = localStorage.getItem('weby_help_theme') || 'light'; } catch (e) {}
  setTheme(saved);
  themeBtn.addEventListener('click', function () {
    setTheme(document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark');
  });

  document.addEventListener('keydown', function (e) {
    if (e.key === '/' && document.activeElement !== searchInput) {
      e.preventDefault();
      searchInput.focus();
    }
    if (e.key === 'Escape') {
      closeDrawer();
      lightbox.classList.remove('open');
    }
  });

  renderSidebar();
  renderGuides();
  if (payload.initialGuideId) openGuide(payload.initialGuideId);
})();
