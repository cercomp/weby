$(document).ready(function() {
  var dropped = false;
  var $builder = $('#menu-builder');
  var $preview = $('#menu-builder-preview');
  var $iframe = $('#menu-preview-iframe');
  var $stage = $('#menu-preview-stage');
  var $loading = $('#menu-preview-loading');
  var $status = $('#menu-preview-status');
  var $autoRefresh = $('#menu-preview-autorefresh');
  var $styleSelect = $('#menu-preview-style');
  var $localeSelect = $('#menu-preview-locale');
  var $toggleBtn = $('#menu-preview-toggle');
  var previewTimer = null;
  var savedScrollY = null;
  var previewHiddenKey = 'weby_menu_preview_hidden';
  var currentMode = $('[data-menu-preview-mode].active').data('menu-preview-mode') || 'bar';

  function setPreviewStatus(text, isError) {
    if (!$status.length) return;
    $status.text(text || '').toggleClass('is-error', Boolean(isError));
  }

  function showPreviewLoading(isLoading) {
    if (!$loading.length) return;
    if (isLoading) {
      $loading.removeAttr('hidden');
      setPreviewStatus($preview.data('loading-text'), false);
    } else {
      $loading.attr('hidden', 'hidden');
    }
  }

  function buildPreviewUrl() {
    var locale = $localeSelect.length ? $localeSelect.val() : '';
    if (currentMode === 'site') {
      var siteUrl = $preview.data('site-url') || '/';
      if (locale) {
        var sep = siteUrl.indexOf('?') === -1 ? '?' : '&';
        siteUrl += sep + 'locale=' + encodeURIComponent(locale);
      }
      return siteUrl;
    }

    var barBase = $preview.data('bar-url') || '';
    var style = $styleSelect.length ? $styleSelect.val() : 'dropdown';
    var params = ['style=' + encodeURIComponent(style)];
    if (locale) params.push('locale=' + encodeURIComponent(locale));
    return barBase + (barBase.indexOf('?') === -1 ? '?' : '&') + params.join('&');
  }

  function captureIframeScroll() {
    if (!$iframe.length) return null;
    try {
      var win = $iframe[0].contentWindow;
      return win ? (win.pageYOffset || win.document.documentElement.scrollTop || 0) : null;
    } catch (e) {
      return null;
    }
  }

  function restoreIframeScroll(y) {
    if (y === null || !$iframe.length) return;
    try {
      $iframe[0].contentWindow.scrollTo(0, y);
    } catch (e) {
      // Ignore cross-origin scroll errors
    }
  }

  function reloadPreview(force) {
    if (!$iframe.length) return;
    if (!force && $builder.hasClass('is-preview-hidden')) return;
    if (!force && $autoRefresh.length && !$autoRefresh.is(':checked')) return;

    savedScrollY = captureIframeScroll();
    showPreviewLoading(true);
    var url = buildPreviewUrl();
    url += (url.indexOf('?') === -1 ? '?' : '&') + '_preview_ts=' + Date.now();
    $iframe.attr('src', url);
  }

  function schedulePreviewReload(force) {
    if (!$iframe.length) return;
    window.clearTimeout(previewTimer);
    previewTimer = window.setTimeout(function() {
      reloadPreview(force);
    }, 250);
  }

  var $undoBtn = $('#menu-builder-undo');
  var undoStack = [];
  var isRestoringUndo = false;
  var lastTreeSnapshot = null;

  function captureTreeSnapshot() {
    var $menuList = $('#main-menu > .menu-res');
    if (!$menuList.length) return null;
    try {
      return {
        html: $('#menu-builder-tree').html(),
        serialized: $menuList.nestedSortable('serialize')
      };
    } catch (e) {
      return null;
    }
  }

  function updateUndoButton() {
    if (!$undoBtn.length) return;
    var count = undoStack.length;
    var baseLabel = $undoBtn.data('label') || 'Desfazer';
    $undoBtn.prop('disabled', count === 0);
    $undoBtn.find('.undo-label').text(count > 0 ? baseLabel + ' (' + count + ')' : baseLabel);
  }

  function initNestedSortable() {
    var $menuList = $('#main-menu > .menu-res');
    if (!$menuList.length) return;

    $menuList.nestedSortable({
      rootID: 'root',
      listType: 'ul',
      handle: '.handle',
      items: 'li',
      opacity: 0.7,
      scroll: true,
      forcePlaceholderSize: true,
      placeholder: 'drop-here',
      tolerance: 'pointer',
      toleranceElement: 'div.menuitem-ctrl',
      isTree: true,
      expandOnHover: 700,
      startCollapsed: false,
      start: function() {
        if (!isRestoringUndo) {
          lastTreeSnapshot = captureTreeSnapshot();
        }
      },
      update: function(event, ui) {
        if (dropped) {
          $(this).nestedSortable('cancel');
          dropped = false;
          return;
        }
        var id = ui.item.attr('id').replace('menu_item_', '');
        var prevSnapshot = lastTreeSnapshot;
        var currentSerialized = $(this).nestedSortable('serialize');
        $.ajax({
          type: 'post',
          data: 'id=' + id + '&' + currentSerialized,
          dataType: 'script',
          complete: function(request, text) {
            if (text === 'success') {
              ui.item.effect('pulsate', { times: 1 }, 350);
              if (!isRestoringUndo && prevSnapshot && prevSnapshot.serialized !== currentSerialized) {
                prevSnapshot.movedId = id;
                undoStack.push(prevSnapshot);
                if (undoStack.length > 20) undoStack.shift();
                updateUndoButton();
              }
              lastTreeSnapshot = captureTreeSnapshot();
              schedulePreviewReload(false);
            } else {
              $('#main-menu > .menu-res').nestedSortable('cancel');
            }
          },
          url: $('#main-menu').data('sort-url')
        });
      }
    });
    lastTreeSnapshot = captureTreeSnapshot();
  }

  if ($undoBtn.length) {
    $undoBtn.on('click', function() {
      if (!undoStack.length || isRestoringUndo) return;
      var prev = undoStack.pop();
      updateUndoButton();
      if (!prev || !prev.serialized || !prev.movedId) return;

      isRestoringUndo = true;
      var sortUrl = $('#main-menu').data('sort-url');
      $.ajax({
        type: 'post',
        url: sortUrl,
        data: 'id=' + encodeURIComponent(prev.movedId) + '&' + prev.serialized,
        dataType: 'script',
        complete: function(request, text) {
          if (text === 'success') {
            $('#menu-builder-tree').html(prev.html);
            initNestedSortable();
            setPreviewStatus($undoBtn.data('done-text') || 'Alteração desfeita', false);
            schedulePreviewReload(true);
          } else {
            setPreviewStatus('Erro ao desfazer ordem.', true);
          }
          isRestoringUndo = false;
          updateUndoButton();
        }
      });
    });
  }

  //// inline quick rename (double-click on menu item title)
  $(document).on('dblclick', '#main-menu .menu-entry-title', function(ev) {
    var $titleWrap = $(this);
    var $entry = $titleWrap.closest('.menu-entry');
    var renameUrl = $entry.data('rename-url');
    if (!renameUrl || $titleWrap.find('input.menu-inline-input').length) return;

    ev.preventDefault();
    ev.stopPropagation();

    var currentTitle = String($entry.attr('data-item-title') || $titleWrap.text().trim());
    var originalHtml = $titleWrap.html();
    var $input = $('<input type="text" class="form-control input-sm menu-inline-input" />').val(currentTitle);
    $titleWrap.empty().append($input);
    $input.trigger('focus').trigger('select');

    var finished = false;
    function cancel() {
      if (finished) return;
      finished = true;
      $titleWrap.html(originalHtml);
    }

    function commit() {
      if (finished) return;
      var nextTitle = $input.val().trim();
      if (!nextTitle || nextTitle === currentTitle) {
        cancel();
        return;
      }
      finished = true;
      $input.prop('disabled', true);
      $.ajax({
        url: renameUrl,
        type: 'PATCH',
        dataType: 'json',
        data: { title: nextTitle },
        success: function(resp) {
          if (resp && resp.ok) {
            $entry.attr('data-item-title', resp.title);
            $titleWrap.html(originalHtml);
            var $inner = $titleWrap.find('a, span').first();
            if ($inner.length) {
              $inner.text(resp.title);
            } else {
              $titleWrap.text(resp.title);
            }
            schedulePreviewReload(true);
          } else {
            $titleWrap.html(originalHtml);
            setPreviewStatus((resp && resp.error) || 'Erro ao renomear.', true);
          }
        },
        error: function(xhr) {
          $titleWrap.html(originalHtml);
          var msg = (xhr.responseJSON && xhr.responseJSON.error) || 'Erro ao renomear.';
          setPreviewStatus(msg, true);
        }
      });
    }

    $input.on('keydown', function(e) {
      if (e.key === 'Enter') {
        e.preventDefault();
        commit();
      } else if (e.key === 'Escape') {
        e.preventDefault();
        cancel();
      }
    });
    $input.on('blur', commit);
  });

  function refreshMenuTree() {
    var indexUrl = $builder.data('index-url');
    if (!indexUrl) return;
    $.ajax({
      url: indexUrl,
      type: 'GET',
      dataType: 'html',
      success: function(html) {
        var $parsed = $('<div>').append($.parseHTML(html));
        var $newTree = $parsed.find('#menu-builder-tree');
        if ($newTree.length) {
          $('#menu-builder-tree').html($newTree.html());
          initNestedSortable();
        }
      }
    });
  }

  initNestedSortable();

  /// toggles sub menu expanded (delegated so it keeps working after AJAX tree refresh)
  $(document).on('click', '#main-menu .disclose', function() {
    $(this).closest('li').toggleClass('mjs-nestedSortable-collapsed').toggleClass('mjs-nestedSortable-expanded');
    return false;
  });

  $(document).on('click', '#main-menu .expand-collapse', function() {
    var $this = $(this);
    var currText = $this.html();
    if ($this.hasClass('collapsed')) {
      $('.mjs-nestedSortable-branch').addClass('mjs-nestedSortable-expanded').removeClass('mjs-nestedSortable-collapsed');
      $this.removeClass('collapsed').html($this.data('alt-text')).data('alt-text', currText);
    } else {
      $('.mjs-nestedSortable-branch').addClass('mjs-nestedSortable-collapsed').removeClass('mjs-nestedSortable-expanded');
      $this.addClass('collapsed').html($this.data('alt-text')).data('alt-text', currText);
    }
    return false;
  });

  //// Drop menu item on another menu tab
  $('#tabs li').not('.active').droppable({
    accept: '.mjs-nestedSortable-branch,.mjs-nestedSortable-leaf',
    hoverClass: 'drop-here',
    tolerance: 'pointer',
    drop: function(event, ui) {
      var drop = $(this);
      var id = ui.draggable.attr('id').replace('menu_item_', '');
      var menuId = drop.data('menu-id');

      dropped = true;
      if (!drop.hasClass('active')) {
        $.ajax({
          type: 'post',
          data: 'id=' + id + '&new_menu_id=' + menuId,
          dataType: 'script',
          complete: function(request, text) {
            if (text === 'success') {
              ui.draggable.remove();
              location = drop.find('a').attr('href');
            }
          },
          url: $('#main-menu').data('change-url')
        });
      }
    }
  });

  /// init menus sortable
  $('#tabs').sortable({
    placeholder: 'drop-here list-group-item',
    forcePlaceholderSize: true,
    tolerance: 'pointer',
    handle: '.handle',
    update: function(event, ui) {
      var $this = $(this);
      if (dropped) {
        $this.sortable('cancel');
        dropped = false;
        return;
      }
      $.ajax({
        type: 'post',
        data: $this.sortable('serialize'),
        dataType: 'script',
        complete: function(request, text) {
          if (text === 'success') ui.item.effect('pulsate', { times: 1 }, 350);
          else $this.sortable('cancel');
        },
        url: $('#tabs').data('url')
      });
    }
  });

  //// live preview events
  if ($iframe.length) {
    $iframe.on('load', function() {
      showPreviewLoading(false);
      setPreviewStatus($preview.data('synced-text'), false);
      if (savedScrollY !== null) {
        restoreIframeScroll(savedScrollY);
        savedScrollY = null;
      }
    });

    $('[data-menu-preview-mode]').on('click', function() {
      currentMode = $(this).data('menu-preview-mode');
      $('[data-menu-preview-mode]').removeClass('active');
      $(this).addClass('active');
      if (currentMode === 'bar') {
        $styleSelect.removeAttr('hidden');
      } else {
        $styleSelect.attr('hidden', 'hidden');
      }
      savedScrollY = 0;
      reloadPreview(true);
    });

    $styleSelect.on('change', function() {
      reloadPreview(true);
    });

    $localeSelect.on('change', function() {
      reloadPreview(true);
    });

    $('[data-menu-viewport]').on('click', function() {
      var viewport = $(this).data('menu-viewport');
      $('[data-menu-viewport]').removeClass('active');
      $(this).addClass('active');
      $stage.removeClass('is-desktop is-tablet is-mobile').addClass('is-' + viewport);
    });

    $('#menu-preview-refresh').on('click', function() {
      reloadPreview(true);
    });
  }

  if ($toggleBtn.length && $builder.length) {
    function applyPreviewVisibility(hidden) {
      $builder.toggleClass('is-preview-hidden', hidden);
      $toggleBtn.attr('aria-pressed', hidden ? 'false' : 'true');
      $toggleBtn.find('.toggle-label').text(hidden ? $toggleBtn.data('show-label') : $toggleBtn.data('hide-label'));
      $toggleBtn.find('i').removeClass('fa-eye fa-eye-slash').addClass(hidden ? 'fa-eye' : 'fa-eye-slash');
      if (!hidden) {
        schedulePreviewReload(true);
      }
    }

    try {
      if (window.localStorage.getItem(previewHiddenKey) === '1') {
        applyPreviewVisibility(true);
      }
    } catch (e) {
      // Ignore storage errors
    }

    $toggleBtn.on('click', function() {
      var shouldHide = !$builder.hasClass('is-preview-hidden');
      applyPreviewVisibility(shouldHide);
      try {
        window.localStorage.setItem(previewHiddenKey, shouldHide ? '1' : '0');
      } catch (e) {
        // Ignore storage errors
      }
    });
  }

  //// menu item drawer (Fase 2)
  var $drawer = $('#menu-item-drawer');
  var $drawerBackdrop = $('#menu-drawer-backdrop');
  var $drawerBody = $('#menu-drawer-body');
  var $drawerTitle = $('#menu-drawer-title');
  var lastDrawerTrigger = null;

  function closeMenuDrawer() {
    if (!$drawer.length) return;
    $drawer.removeClass('is-open').attr('aria-hidden', 'true');
    $drawerBackdrop.attr('hidden', 'hidden');
    if (lastDrawerTrigger && typeof lastDrawerTrigger.focus === 'function') {
      lastDrawerTrigger.focus();
      lastDrawerTrigger = null;
    }
  }

  function openMenuDrawer(url, titleText, triggerEl) {
    if (!$drawer.length || !url) return false;
    lastDrawerTrigger = triggerEl || document.activeElement;
    var drawerUrl = url + (url.indexOf('?') === -1 ? '?' : '&') + 'drawer=1';
    $drawerTitle.text(titleText || $drawer.data('edit-title') || 'Editar item');
    $drawerBody.html('<div class="component-drawer-loading"><i class="fa fa-spinner fa-spin" aria-hidden="true"></i> ' + ($drawer.data('loading-text') || 'Carregando...') + '</div>');
    $drawerBackdrop.removeAttr('hidden');
    $drawer.addClass('is-open').attr('aria-hidden', 'false');

    var $closeBtn = $drawer.find('.component-drawer-close');
    if ($closeBtn.length) {
      window.setTimeout(function() { $closeBtn.trigger('focus'); }, 20);
    }

    $.ajax({
      url: drawerUrl,
      type: 'GET',
      dataType: 'html',
      success: function(html) {
        $drawerBody.html(html);
        var $firstInput = $drawerBody.find('input:visible:not([disabled]), select:visible:not([disabled]), textarea:visible:not([disabled])').first();
        if ($firstInput.length) {
          $firstInput.trigger('focus');
        }
      },
      error: function() {
        $drawerBody.html('<div class="alert alert-danger">' + ($drawer.data('error-text') || 'Erro ao carregar formulário.') + '</div>');
      }
    });
    return true;
  }

  if ($drawer.length) {
    $(document).on('click', '#new-menu-item-btn, #main-menu .add-subitem', function(ev) {
      if (ev.metaKey || ev.ctrlKey || ev.shiftKey) return;
      if (openMenuDrawer($(this).attr('href'), $drawer.data('new-title'), this)) {
        ev.preventDefault();
      }
    });

    $(document).on('click', '#main-menu .dropmic-menu a[href*="/edit"]', function(ev) {
      if (ev.metaKey || ev.ctrlKey || ev.shiftKey) return;
      if (openMenuDrawer($(this).attr('href'), $drawer.data('edit-title'), this)) {
        ev.preventDefault();
      }
    });

    $(document).on('click', '[data-dismiss-menu-drawer="true"], #menu-drawer-backdrop', function() {
      closeMenuDrawer();
    });

    $(document).on('keydown', function(ev) {
      if (ev.key === 'Escape' && $drawer.hasClass('is-open')) {
        closeMenuDrawer();
      }
    });

    $drawerBody.on('submit', 'form', function(ev) {
      ev.preventDefault();
      var $form = $(this);
      var formData = new FormData(this);
      var $submit = $form.find('[type="submit"]');
      $submit.prop('disabled', true);

      $.ajax({
        url: $form.attr('action'),
        type: $form.attr('method') || 'POST',
        data: formData,
        processData: false,
        contentType: false,
        success: function(resp) {
          if (resp && resp.ok) {
            closeMenuDrawer();
            setPreviewStatus($drawer.data('saved-text') || 'Item salvo!', false);
            refreshMenuTree();
            schedulePreviewReload(true);
          } else {
            $drawerBody.html(resp);
          }
        },
        error: function(xhr) {
          if (xhr.status === 422 && xhr.responseText) {
            $drawerBody.html(xhr.responseText);
          } else {
            setPreviewStatus($drawer.data('error-text') || 'Erro ao salvar item.', true);
            $submit.prop('disabled', false);
          }
        }
      });
    });
  }

  //// ajax enable disable menu item
  appendToggleHandle('.toggle-menu-item', '.menuitem-ctrl');
  $(document).on('ajax:success', '.toggle-menu-item', function() {
    schedulePreviewReload(false);
  });
});
