/*
 * WebyUploader - Modern direct-to-S3/Ceph upload helper (zero iframe-transport).
 * Provides drag-and-drop, keyboard accessibility, client-side validation,
 * bounded concurrency queue, direct PUT & multipart (>5 MB), real XHR progress
 * bar, retry with automatic fallback to multipart form upload when S3 is absent.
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
    options = options || {};
    this.presignUrl = options.presignUrl || '/admin/uploads/presign';
    this.completeUrl = options.completeUrl || '/admin/uploads/complete';
    this.multipartInitUrl = options.multipartInitUrl || '/admin/uploads/multipart_init';
    this.multipartCompleteUrl = options.multipartCompleteUrl || '/admin/uploads/multipart_complete';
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

  WebyUploader.prototype.postJson = function (url, payload, fallbackError) {
    var token = getCsrfToken();
    return fetch(url, {
      method: 'POST',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-CSRF-Token': token
      },
      body: JSON.stringify(payload)
    }).then(function (resp) {
      return resp.json().then(function (data) {
        if (!resp.ok) {
          throw new Error((data && (data.error || (data.errors && data.errors.join(', ')))) || fallbackError);
        }
        return data;
      });
    });
  };

  WebyUploader.prototype.presign = function (file) {
    return this.postJson(
      this.presignUrl,
      {
        scope: this.scope,
        filename: file.name,
        content_type: file.type || 'application/octet-stream',
        byte_size: file.size
      },
      'Falha ao autorizar upload.'
    );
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
    return this.postJson(
      this.completeUrl,
      {
        scope: this.scope,
        key: key
      },
      'Falha ao confirmar upload no servidor.'
    );
  };

  WebyUploader.prototype.multipartInit = function (file) {
    return this.postJson(
      this.multipartInitUrl,
      {
        scope: this.scope,
        filename: file.name,
        content_type: file.type || 'application/octet-stream',
        byte_size: file.size
      },
      'Falha ao iniciar upload multipart.'
    );
  };

  WebyUploader.prototype.multipartComplete = function (key, uploadId, parts) {
    return this.postJson(
      this.multipartCompleteUrl,
      {
        scope: this.scope,
        key: key,
        upload_id: uploadId,
        parts: parts
      },
      'Falha ao concluir upload multipart.'
    );
  };

  WebyUploader.prototype.withRetry = function (fn, retriesLeft) {
    var self = this;
    var left = typeof retriesLeft === 'number' ? retriesLeft : this.maxRetries;
    return fn().catch(function (err) {
      if (left <= 0) throw err;
      return self.withRetry(fn, left - 1);
    });
  };

  WebyUploader.prototype.uploadMultipart = function (file, onProgress) {
    var self = this;
    return this.multipartInit(file).then(function (initData) {
      if (initData.mode === 'fallback_form') {
        return { mode: 'fallback_form', reason: initData.reason || 's3_not_configured' };
      }

      var partSize = initData.part_size || (5 * 1024 * 1024);
      var parts = initData.parts || [];
      var uploadedByPart = {};
      var completedParts = [];
      var index = 0;

      function emitProgress() {
        if (typeof onProgress !== 'function') return;
        var sum = 0;
        Object.keys(uploadedByPart).forEach(function (k) { sum += uploadedByPart[k]; });
        var pct = Math.min(99, Math.round((sum / file.size) * 100));
        onProgress(pct);
      }

      function uploadNextPart() {
        if (index >= parts.length) return Promise.resolve();
        var part = parts[index++];
        var start = (part.part_number - 1) * partSize;
        var end = Math.min(start + partSize, file.size);
        var chunk = file.slice(start, end);

        return self.withRetry(function () {
          return new Promise(function (resolve, reject) {
            var xhr = new XMLHttpRequest();
            xhr.open('PUT', part.upload_url, true);
            xhr.upload.onprogress = function (ev) {
              if (ev.lengthComputable) {
                uploadedByPart[part.part_number] = ev.loaded;
                emitProgress();
              }
            };
            xhr.onload = function () {
              if (xhr.status >= 200 && xhr.status < 300) {
                uploadedByPart[part.part_number] = chunk.size;
                emitProgress();
                var etag = xhr.getResponseHeader('ETag') || '';
                completedParts.push({ part_number: part.part_number, etag: etag });
                resolve();
              } else {
                reject(new Error('Erro S3 Multipart HTTP ' + xhr.status));
              }
            };
            xhr.onerror = function () {
              reject(new Error('Falha de rede na parte ' + part.part_number));
            };
            xhr.send(chunk);
          });
        }).then(uploadNextPart);
      }

      var workers = [];
      var concurrency = Math.min(self.maxConcurrent, parts.length || 1);
      for (var w = 0; w < concurrency; w++) {
        workers.push(uploadNextPart());
      }

      return Promise.all(workers).then(function () {
        return self.multipartComplete(initData.key, initData.upload_id, completedParts);
      }).then(function (completeData) {
        if (typeof onProgress === 'function') onProgress(100);
        return {
          mode: 's3_multipart',
          key: initData.key,
          upload: completeData.upload
        };
      });
    });
  };

  WebyUploader.prototype.uploadFile = function (file, onProgress) {
    var self = this;
    var check = this.validateFile(file);
    if (!check.valid) {
      return Promise.reject(new Error(check.error));
    }

    return this.presign(file).then(function (presignData) {
      if (!presignData || presignData.mode === 'fallback_form') {
        return { mode: 'fallback_form', reason: (presignData && presignData.reason) || 's3_not_configured' };
      }

      if (presignData.multipart_recommended) {
        return self.uploadMultipart(file, onProgress);
      }

      return self.withRetry(function () {
        return self.uploadDirectPut(file, presignData, onProgress);
      }).then(function () {
        return self.complete(presignData.key);
      }).then(function (completeData) {
        return {
          mode: 's3_direct',
          key: presignData.key,
          upload: completeData.upload
        };
      });
    });
  };

  WebyUploader.renderProgress = function (container, percent) {
    if (!container) return;
    var pct = Math.max(0, Math.min(100, Math.round(percent || 0)));
    var bar = container.querySelector('.weby-upload-progress-bar');
    var label = container.querySelector('.weby-upload-progress-label');
    if (!bar) {
      container.innerHTML =
        '<div class="weby-upload-progress" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' + pct + '">' +
        '  <div class="weby-upload-progress-bar" style="width:' + pct + '%;height:6px;background:#1e3a8a;border-radius:3px;transition:width 120ms ease;"></div>' +
        '</div>' +
        '<small class="weby-upload-progress-label">' + pct + '%</small>';
    } else {
      bar.style.width = pct + '%';
      var wrap = container.querySelector('.weby-upload-progress');
      if (wrap) wrap.setAttribute('aria-valuenow', String(pct));
      if (label) label.textContent = pct + '%';
    }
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

  // Integrates direct S3/Ceph upload into the repository dialog modal (#ajax-upload-form)
  // without modifying legacy lib/assets/javascripts/repository.dialog.upload.js.
  WebyUploader.attachDialogForm = function (formEl) {
    if (!formEl || formEl.dataset.webyDirectBound === 'true') return;
    formEl.dataset.webyDirectBound = 'true';

    var uploader = new WebyUploader({ scope: 'repository' });
    var bypassingToFallback = false;

    formEl.addEventListener('submit', function (ev) {
      if (bypassingToFallback) {
        bypassingToFallback = false;
        return;
      }

      var fileInput = formEl.querySelector('#fileupload');
      if (!fileInput || !fileInput.files || !fileInput.files.length) return;

      ev.preventDefault();
      ev.stopImmediatePropagation();

      var file = fileInput.files[0];
      var progressEl = document.getElementById('upload-file-progress');
      var resultsEl = document.getElementById('results');
      var submitBtn = formEl.querySelector('.send-file');

      if (submitBtn) submitBtn.disabled = true;
      if (progressEl) progressEl.style.display = 'block';

      uploader.uploadFile(file).then(function (result) {
        if (result.mode === 'fallback_form') {
          if (submitBtn) submitBtn.disabled = false;
          if (progressEl) progressEl.style.display = 'none';
          bypassingToFallback = true;
          if (global.jQuery) {
            global.jQuery(formEl).trigger('submit');
          }
          return null;
        }

        var descEl = formEl.querySelector('#repository_description');
        var titleEl = formEl.querySelector('#repository_title');
        var legendEl = formEl.querySelector('#repository_legend');
        var siteEl = document.querySelector('#dialog-repository-search #site_id');
        var actionUrl = formEl.getAttribute('action') + '.json';

        return uploader.postJson(
          actionUrl,
          {
            direct_upload_key: result.key,
            repository: {
              description: descEl ? descEl.value : '',
              title: titleEl ? titleEl.value : '',
              legend: legendEl ? legendEl.value : '',
              site_id: siteEl ? siteEl.value : ''
            }
          },
          'Falha ao salvar arquivo no repositório.'
        ).then(function (data) {
          formEl.reset();
          var nameSpan = formEl.querySelector('.file-name');
          if (nameSpan) nameSpan.textContent = '';
          if (resultsEl && data && data.repository) {
            var span = document.createElement('span');
            span.className = 'label label-success';
            span.textContent = data.repository.description + ' (' + data.repository.archive_file_name + ') - ' + (data.message || 'Enviado');
            resultsEl.insertBefore(span, resultsEl.firstChild);
          }
        });
      }).catch(function (err) {
        if (resultsEl) {
          var span = document.createElement('span');
          span.className = 'label label-important';
          span.textContent = (err && err.message) || 'Erro ao enviar arquivo.';
          resultsEl.insertBefore(span, resultsEl.firstChild);
        }
      }).finally(function () {
        if (!bypassingToFallback) {
          if (submitBtn) submitBtn.disabled = false;
          if (progressEl) progressEl.style.display = 'none';
        }
      });
    }, true);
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

    var dialogForms = document.querySelectorAll('[data-weby-direct-dialog="true"]');
    for (var j = 0; j < dialogForms.length; j++) {
      WebyUploader.attachDialogForm(dialogForms[j]);
    }
  });

  global.WebyUploader = WebyUploader;
})(window);
