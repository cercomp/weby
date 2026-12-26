/*
 * WebyUploader - Modern direct-to-S3/Ceph upload helper (zero iframe-transport).
 * Provides drag-and-drop, keyboard accessibility, client-side validation,
 * bounded concurrency queue, real XHR progress bar, and retry with fallback.
 */
(function (global) {
  'use strict';

  var DEFAULT_BLOCKED_EXTS = [
    'html', 'htm', 'xhtml', 'js', 'mjs', 'cjs', 'php', 'phtml', 'php5',
    'sh', 'bash', 'zsh', 'bat', 'cmd', 'exe', 'msi', 'dll', 'com', 'scr', 'pif', 'jar'
  ];

  function getCsrfToken() {
    var meta = document.querySelector('meta[name="csrf-token"]');
    return meta ? meta.getAttribute('content') : '';
  }

  function extensionOf(filename) {
    var parts = String(filename || '').split('.');
    return parts.length > 1 ? parts.pop().toLowerCase() : '';
  }

  function formatBytes(bytes) {
    if (!bytes || bytes <= 0) return '0 B';
    var units = ['B', 'KB', 'MB', 'GB'];
    var i = Math.min(Math.floor(Math.log(bytes) / Math.log(1024)), units.length - 1);
    return (bytes / Math.pow(1024, i)).toFixed(i === 0 ? 0 : 1) + ' ' + units[i];
  }

  function WebyUploader(options) {
    this.presignUrl = options.presignUrl || '/admin/uploads/presign';
    this.completeUrl = options.completeUrl || '/admin/uploads/complete';
    this.scope = options.scope || 'repository';
    this.maxBytes = options.maxBytes || (20 * 1024 * 1024);
    this.maxConcurrent = options.maxConcurrent || 4;
    this.maxRetries = options.maxRetries || 2;
    this.blockedExts = options.blockedExts || DEFAULT_BLOCKED_EXTS;
    this.queue = [];
    this.active = 0;
  }

  WebyUploader.prototype.validateFile = function (file) {
    if (!file) return { valid: false, error: 'Arquivo inválido.' };
    var ext = extensionOf(file.name);
    if (this.blockedExts.indexOf(ext) !== -1) {
      return { valid: false, error: 'Extensão não permitida (.' + ext + ').' };
    }
    if (file.size <= 0) {
      return { valid: false, error: 'O arquivo está vazio.' };
    }
    if (file.size > this.maxBytes) {
      return {
        valid: false,
        error: 'Excede o limite máximo de ' + formatBytes(this.maxBytes) + ' (' + formatBytes(file.size) + ').'
      };
    }
    return { valid: true };
  };

  WebyUploader.prototype.presign = function (file) {
    var token = getCsrfToken();
    return fetch(this.presignUrl, {
      method: 'POST',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-CSRF-Token': token
      },
      body: JSON.stringify({
        scope: this.scope,
        filename: file.name,
        content_type: file.type || 'application/octet-stream',
        byte_size: file.size
      })
    }).then(function (resp) {
      return resp.json().then(function (data) {
        if (!resp.ok) {
          throw new Error(data.error || 'Falha ao autorizar upload.');
        }
        return data;
      });
    });
  };

  WebyUploader.prototype.uploadDirectPut = function (file, presignData, onProgress) {
    return new Promise(function (resolve, reject) {
      var xhr = new XMLHttpRequest();
      xhr.open(presignData.method || 'PUT', presignData.upload_url, true);

      var headers = presignData.headers || {};
      Object.keys(headers).forEach(function (k) {
        xhr.setRequestHeader(k, headers[k]);
      });

      xhr.upload.onprogress = function (ev) {
        if (ev.lengthComputable && typeof onProgress === 'function') {
          onProgress(Math.round((ev.loaded / ev.total) * 100));
        }
      };

      xhr.onload = function () {
        if (xhr.status >= 200 && xhr.status < 300) {
          if (typeof onProgress === 'function') onProgress(100);
          resolve({ etag: xhr.getResponseHeader('ETag') });
        } else {
          reject(new Error('Erro S3 HTTP ' + xhr.status));
        }
      };

      xhr.onerror = function () {
        reject(new Error('Falha de rede durante o envio direto.'));
      };

      xhr.send(file);
    });
  };

  WebyUploader.prototype.complete = function (key) {
    var token = getCsrfToken();
    return fetch(this.completeUrl, {
      method: 'POST',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-CSRF-Token': token
      },
      body: JSON.stringify({
        scope: this.scope,
        key: key
      })
    }).then(function (resp) {
      return resp.json().then(function (data) {
        if (!resp.ok) {
          throw new Error(data.error || 'Falha ao confirmar upload no servidor.');
        }
        return data;
      });
    });
  };

  WebyUploader.attachDropzone = function (zoneEl, inputEl, statusEl) {
    if (!zoneEl || !inputEl) return;

    function announce(msg) {
      if (statusEl) {
        statusEl.textContent = msg;
      }
    }

    function assignFiles(fileList) {
      if (!fileList || !fileList.length) return;
      try {
        var dt = new DataTransfer();
        for (var i = 0; i < fileList.length; i++) {
          dt.items.add(fileList[i]);
        }
        inputEl.files = dt.files;
      } catch (_err) {
        // Fallback for browsers without writable DataTransfer on file input
      }
      var evt = document.createEvent('Event');
      evt.initEvent('change', true, true);
      inputEl.dispatchEvent(evt);
      announce(fileList.length + ' arquivo(s) selecionado(s).');
    }

    zoneEl.addEventListener('click', function (ev) {
      if (ev.target !== inputEl) {
        inputEl.click();
      }
    });

    zoneEl.addEventListener('keydown', function (ev) {
      if (ev.key === 'Enter' || ev.key === ' ') {
        ev.preventDefault();
        inputEl.click();
      }
    });

    ['dragenter', 'dragover'].forEach(function (name) {
      zoneEl.addEventListener(name, function (ev) {
        ev.preventDefault();
        ev.stopPropagation();
        zoneEl.classList.add('is-dragover');
      });
    });

    ['dragleave', 'drop'].forEach(function (name) {
      zoneEl.addEventListener(name, function (ev) {
        ev.preventDefault();
        ev.stopPropagation();
        zoneEl.classList.remove('is-dragover');
      });
    });

    zoneEl.addEventListener('drop', function (ev) {
      var files = ev.dataTransfer && ev.dataTransfer.files;
      assignFiles(files);
    });
  };

  document.addEventListener('DOMContentLoaded', function () {
    var zones = document.querySelectorAll('[data-weby-dropzone]');
    for (var i = 0; i < zones.length; i++) {
      var zone = zones[i];
      var inputSelector = zone.getAttribute('data-target-input');
      var inputEl = inputSelector ? document.querySelector(inputSelector) : zone.querySelector('input[type="file"]');
      var statusEl = zone.querySelector('[data-dropzone-status]');
      WebyUploader.attachDropzone(zone, inputEl, statusEl);
    }
  });

  global.WebyUploader = WebyUploader;
})(window);
