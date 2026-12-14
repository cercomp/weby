(function () {
  'use strict';

  function copyText(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      return navigator.clipboard.writeText(text);
    }
    return new Promise(function (resolve, reject) {
      try {
        const input = document.createElement('textarea');
        input.value = text;
        input.setAttribute('readonly', '');
        input.style.position = 'fixed';
        input.style.opacity = '0';
        document.body.appendChild(input);
        input.select();
        const ok = document.execCommand('copy');
        document.body.removeChild(input);
        if (ok) resolve();
        else reject(new Error('copy failed'));
      } catch (e) {
        reject(e);
      }
    });
  }

  function flashButtonLabel(btn, tempText) {
    const original = btn.dataset.defaultLabel || btn.textContent.trim();
    btn.dataset.defaultLabel = original;
    btn.textContent = tempText;
    btn.classList.add('is-copied');
    setTimeout(function () {
      btn.textContent = original;
      btn.classList.remove('is-copied');
    }, 2000);
  }

  function csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]');
    return meta ? meta.getAttribute('content') : '';
  }

  document.addEventListener('click', function (ev) {
    const copyBtn = ev.target.closest('[data-copy-short-url]');
    if (copyBtn) {
      ev.preventDefault();
      const url = copyBtn.dataset.copyShortUrl;
      if (!url) return;
      copyText(url).then(function () {
        flashButtonLabel(copyBtn, copyBtn.dataset.copiedLabel || 'Copiado!');
      });
      return;
    }

    const quickBtn = ev.target.closest('[data-quick-shorten-endpoint]');
    if (quickBtn) {
      ev.preventDefault();
      if (quickBtn.disabled) return;

      const endpoint = quickBtn.dataset.quickShortenEndpoint;
      const targetUrl = quickBtn.dataset.targetUrl || window.location.pathname + window.location.search;
      const title = quickBtn.dataset.targetTitle || document.title;

      quickBtn.disabled = true;

      fetch(endpoint, {
        method: 'POST',
        credentials: 'same-origin',
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-CSRF-Token': csrfToken()
        },
        body: JSON.stringify({ target_url: targetUrl, title: title })
      })
        .then(function (resp) {
          if (!resp.ok) throw new Error('HTTP ' + resp.status);
          return resp.json();
        })
        .then(function (data) {
          if (!data || !data.short_url) throw new Error('Invalid payload');
          quickBtn.dataset.copyShortUrl = data.short_url;
          quickBtn.removeAttribute('data-quick-shorten-endpoint');
          return copyText(data.short_url).then(function () {
            flashButtonLabel(quickBtn, quickBtn.dataset.copiedLabel || 'Link curto copiado!');
          });
        })
        .catch(function () {
          flashButtonLabel(quickBtn, quickBtn.dataset.errorLabel || 'Erro ao encurtar');
        })
        .finally(function () {
          quickBtn.disabled = false;
        });
    }
  });
})();
