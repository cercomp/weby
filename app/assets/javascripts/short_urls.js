(function () {
  'use strict';

  const shortCache = new Map();
  let dialogBackdrop = null;
  let lastTrigger = null;
  let currentShare = { url: '', title: '' };

  const CHANNEL_ICONS = {
    whatsapp: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 11.5a8.38 8.38 0 0 1-.9 3.8 8.5 8.5 0 0 1-7.6 4.7 8.38 8.38 0 0 1-3.8-.9L3 21l1.9-5.7a8.38 8.38 0 0 1-.9-3.8 8.5 8.5 0 0 1 4.7-7.6 8.38 8.38 0 0 1 3.8-.9h.5a8.48 8.48 0 0 1 8 8v.5z"/></svg>',
    telegram: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="22" y1="2" x2="11" y2="13"/><polygon points="22 2 15 22 11 13 2 9 22 2"/></svg>',
    facebook: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M18 2h-3a5 5 0 0 0-5 5v3H7v4h3v8h4v-8h3l1-4h-4V7a1 1 0 0 1 1-1h3z"/></svg>',
    x: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 4l16 16"/><path d="M20 4L4 20"/></svg>',
    linkedin: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M16 8a6 6 0 0 1 6 6v7h-4v-7a2 2 0 0 0-2-2 2 2 0 0 0-2 2v7h-4v-7a6 6 0 0 1 6-6z"/><rect x="2" y="9" width="4" height="12"/><circle cx="4" cy="4" r="2"/></svg>',
    email: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="4" width="20" height="16" rx="2"/><polyline points="22,6 12,13 2,6"/></svg>',
    native: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><line x1="8.59" y1="13.51" x2="15.42" y2="17.49"/><line x1="15.41" y1="6.51" x2="8.59" y2="10.49"/></svg>',
    close: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/></svg>'
  };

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

  function buildChannelHref(channel, url, title) {
    const encUrl = encodeURIComponent(url);
    const encTitle = encodeURIComponent(title || '');
    const combined = encodeURIComponent((title ? title + '\n' : '') + url);

    switch (channel) {
      case 'whatsapp':
        return 'https://api.whatsapp.com/send?text=' + combined;
      case 'telegram':
        return 'https://t.me/share/url?url=' + encUrl + '&text=' + encTitle;
      case 'facebook':
        return 'https://www.facebook.com/sharer/sharer.php?u=' + encUrl;
      case 'x':
        return 'https://twitter.com/intent/tweet?text=' + encTitle + '&url=' + encUrl;
      case 'linkedin':
        return 'https://www.linkedin.com/sharing/share-offsite/?url=' + encUrl;
      case 'email':
        return 'mailto:?subject=' + encTitle + '&body=' + combined;
      default:
        return url;
    }
  }

  function ensureDialog() {
    if (dialogBackdrop) return dialogBackdrop;

    const backdrop = document.createElement('div');
    backdrop.className = 'weby-share-backdrop';
    backdrop.hidden = true;
    backdrop.innerHTML =
      '<div class="weby-share-dialog" role="dialog" aria-modal="true" aria-labelledby="weby-share-dialog-title">' +
        '<div class="weby-share-header">' +
          '<h2 class="weby-share-title" id="weby-share-dialog-title">Compartilhar</h2>' +
          '<button type="button" class="weby-share-close" data-weby-share-close aria-label="Fechar">' +
            CHANNEL_ICONS.close +
          '</button>' +
        '</div>' +
        '<div class="weby-share-channels" data-weby-share-channels>' +
          renderChannelLink('whatsapp', 'WhatsApp') +
          renderChannelLink('telegram', 'Telegram') +
          renderChannelLink('facebook', 'Facebook') +
          renderChannelLink('x', 'X') +
          renderChannelLink('linkedin', 'LinkedIn') +
          renderChannelLink('email', 'E-mail') +
          (navigator.share
            ? '<button type="button" class="weby-share-channel is-native" data-weby-share-native>' +
                '<span class="weby-share-channel-icon">' + CHANNEL_ICONS.native + '</span>' +
                '<span class="weby-share-channel-label">Mais</span>' +
              '</button>'
            : '') +
        '</div>' +
        '<div class="weby-share-url-row">' +
          '<input type="text" class="weby-share-url-input" data-weby-share-input readonly aria-label="Link para compartilhar">' +
          '<button type="button" class="weby-share-copy-btn" data-weby-share-copy data-default-label="Copiar" data-copied-label="Copiado!">Copiar</button>' +
        '</div>' +
        '<p class="weby-share-status" data-weby-share-status aria-live="polite"></p>' +
      '</div>';

    document.body.appendChild(backdrop);

    backdrop.addEventListener('click', function (ev) {
      if (ev.target === backdrop || ev.target.closest('[data-weby-share-close]')) {
        closeDialog();
        return;
      }

      const copyBtn = ev.target.closest('[data-weby-share-copy]');
      if (copyBtn) {
        const input = backdrop.querySelector('[data-weby-share-input]');
        const value = input ? input.value : currentShare.url;
        if (!value) return;
        copyText(value).then(function () {
          flashButtonLabel(copyBtn, copyBtn.dataset.copiedLabel || 'Copiado!');
        });
        return;
      }

      const nativeBtn = ev.target.closest('[data-weby-share-native]');
      if (nativeBtn && navigator.share) {
        navigator.share({
          title: currentShare.title,
          url: currentShare.url
        }).catch(function () {});
      }
    });

    const input = backdrop.querySelector('[data-weby-share-input]');
    if (input) {
      input.addEventListener('focus', function () { input.select(); });
      input.addEventListener('click', function () { input.select(); });
    }

    document.addEventListener('keydown', function (ev) {
      if (ev.key === 'Escape' && dialogBackdrop && !dialogBackdrop.hidden) {
        closeDialog();
      }
    });

    dialogBackdrop = backdrop;
    return backdrop;
  }

  function renderChannelLink(key, label) {
    const targetAttr = key === 'email' ? '' : ' target="_blank" rel="noopener noreferrer"';
    return '<a class="weby-share-channel is-' + key + '" data-weby-share-channel="' + key + '" href="#"' + targetAttr + '>' +
      '<span class="weby-share-channel-icon">' + CHANNEL_ICONS[key] + '</span>' +
      '<span class="weby-share-channel-label">' + label + '</span>' +
    '</a>';
  }

  function updateDialogLinks(url, title, statusText) {
    if (!dialogBackdrop) return;
    currentShare = { url: url, title: title || '' };

    const input = dialogBackdrop.querySelector('[data-weby-share-input]');
    if (input) input.value = url;

    const status = dialogBackdrop.querySelector('[data-weby-share-status]');
    if (status) status.textContent = statusText || '';

    dialogBackdrop.querySelectorAll('[data-weby-share-channel]').forEach(function (link) {
      const channel = link.dataset.webyShareChannel;
      link.href = buildChannelHref(channel, url, title);
    });
  }

  function openShareModal(options) {
    const backdrop = ensureDialog();
    const fallbackUrl = options.url || window.location.href;
    const targetPath = options.path || (window.location.pathname + window.location.search);
    const title = options.title || document.title;
    const endpoint = options.shortenEndpoint || '/r/shorten';
    const labels = options.labels || {};

    const titleEl = backdrop.querySelector('#weby-share-dialog-title');
    if (titleEl && labels.heading) titleEl.textContent = labels.heading;

    const copyBtn = backdrop.querySelector('[data-weby-share-copy]');
    if (copyBtn) {
      if (labels.copy) {
        copyBtn.textContent = labels.copy;
        copyBtn.dataset.defaultLabel = labels.copy;
      }
      if (labels.copied) copyBtn.dataset.copiedLabel = labels.copied;
      copyBtn.classList.remove('is-copied');
    }

    const cachedShort = options.shortUrl || shortCache.get(targetPath);
    if (cachedShort) {
      updateDialogLinks(cachedShort, title, '');
    } else {
      updateDialogLinks(fallbackUrl, title, labels.generating || 'Gerando link curto...');
      requestShortUrl(endpoint, targetPath, title, fallbackUrl);
    }

    const channelsContainer = backdrop.querySelector('[data-weby-share-channels]');
    if (channelsContainer) {
      const hasFilter = Array.isArray(options.channels);
      const allowed = hasFilter ? new Set(options.channels) : null;
      let visibleCount = 0;

      channelsContainer.querySelectorAll('[data-weby-share-channel]').forEach(function (link) {
        const channel = link.dataset.webyShareChannel;
        const show = !allowed || allowed.has(channel);
        link.hidden = !show;
        link.style.display = show ? '' : 'none';
        if (show) visibleCount += 1;
      });

      const nativeBtn = channelsContainer.querySelector('[data-weby-share-native]');
      if (nativeBtn) visibleCount += 1;
      channelsContainer.hidden = visibleCount === 0;
    }

    backdrop.hidden = false;
    document.body.classList.add('weby-share-modal-open');

    const closeBtn = backdrop.querySelector('[data-weby-share-close]');
    if (closeBtn) closeBtn.focus();
  }

  function requestShortUrl(endpoint, targetPath, title, fallbackUrl) {
    fetch(endpoint, {
      method: 'POST',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-CSRF-Token': csrfToken()
      },
      body: JSON.stringify({ target_url: targetPath, title: title })
    })
      .then(function (resp) {
        if (!resp.ok) throw new Error('HTTP ' + resp.status);
        return resp.json();
      })
      .then(function (data) {
        if (data && data.short_url) {
          shortCache.set(targetPath, data.short_url);
          updateDialogLinks(data.short_url, title, '');
        } else {
          updateDialogLinks(fallbackUrl, title, '');
        }
      })
      .catch(function () {
        updateDialogLinks(fallbackUrl, title, '');
      });
  }

  function closeDialog() {
    if (!dialogBackdrop) return;
    dialogBackdrop.hidden = true;
    document.body.classList.remove('weby-share-modal-open');
    if (lastTrigger && typeof lastTrigger.focus === 'function') {
      lastTrigger.focus();
    }
    lastTrigger = null;
  }

  window.WebyShareSheet = {
    open: openShareModal,
    close: closeDialog
  };

  document.addEventListener('click', function (ev) {
    const trigger = ev.target.closest('[data-weby-share-trigger]');
    if (trigger) {
      ev.preventDefault();
      lastTrigger = trigger;
      openShareModal({
        url: trigger.dataset.shareUrl || window.location.href,
        path: trigger.dataset.sharePath || window.location.pathname,
        title: trigger.dataset.shareTitle || document.title,
        shortUrl: trigger.dataset.shareShortUrl || '',
        shortenEndpoint: trigger.dataset.shareShortenEndpoint || '/r/shorten',
        channels: trigger.hasAttribute('data-share-channels')
          ? trigger.dataset.shareChannels.split(',').filter(Boolean)
          : null,
        labels: {
          heading: trigger.dataset.labelHeading,
          copy: trigger.dataset.labelCopy,
          copied: trigger.dataset.labelCopied,
          generating: trigger.dataset.labelGenerating
        }
      });
      return;
    }

    const copyBtn = ev.target.closest('[data-copy-short-url]');
    if (copyBtn) {
      ev.preventDefault();
      const url = copyBtn.dataset.copyShortUrl;
      if (!url) return;
      copyText(url).then(function () {
        flashButtonLabel(copyBtn, copyBtn.dataset.copiedLabel || 'Copiado!');
      });
    }
  });
})();
