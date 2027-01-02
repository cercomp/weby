$(document).ready(function(){
  /// styles sortable
  $('#style_list').sortable({
    axis: 'y',
    dropOnEmpty:false,
    handle: '.handle',
    items: 'tbody > tr',
    opacity: 0.6,
    scroll: true,
    forcePlaceholderSize: true,
    placeholder: 'drop-here',
    tolerance: 'pointer',
    start: function (event, ui){
      ui.placeholder.html('<td colspan="'+ui.helper.find('td').length+'">&nbsp;</td>');
    },
    update: function(ev, ui){
      var $this = $(this);
      $.ajax({
        url: $this.data('url'),
        type: 'post',
        data: $this.sortable('serialize'),
        dataType: 'script',
        complete: function(request){ ui.item.effect('pulsate', {times: 1}, 350); },
        error: function(){ $(this).sortable('cancel'); }
      });
    }
  });

  ///// styles collapse
  $('.toggle-styles').click(function(){
    var $this = $(this);
    var $icon = $this.find('.glyphicon');
    $('.style-site-' + $this.data('site')).toggle();
    if ($icon.hasClass('glyphicon-chevron-down')){
      $icon.addClass('glyphicon-chevron-right').removeClass('glyphicon-chevron-down')
    }else{
      $icon.addClass('glyphicon-chevron-down').removeClass('glyphicon-chevron-right')
    }
  });

  ///// live preview controller (Fase 1 WYSIWYG)
  var $builder = $('#skin-builder');
  var $preview = $('#skin-builder-preview');
  var $iframe = $('#skin-preview-iframe');
  var $stage = $('#skin-preview-stage');
  var $loading = $('#skin-preview-loading');
  var $status = $('#skin-preview-status');
  var $autoRefresh = $('#skin-preview-autorefresh');
  var $externalLink = $('#skin-preview-external');
  var $toggleBtn = $('#skin-preview-toggle');
  var previewTimer = null;
  var savedScrollY = null;
  var previewHiddenKey = 'weby_skin_preview_hidden';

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
    try {
      var currentSrc = $iframe.attr('src');
      if (currentSrc) {
        var sep = currentSrc.indexOf('?') === -1 ? '?' : '&';
        var cleanSrc = currentSrc.replace(/([?&])_preview_ts=\d+(&?)/, function(_, p1, p2) {
          return p2 ? p1 : '';
        });
        sep = cleanSrc.indexOf('?') === -1 ? '?' : '&';
        $iframe.attr('src', cleanSrc + sep + '_preview_ts=' + Date.now());
      }
    } catch (e) {
      showPreviewLoading(false);
    }
  }

  function schedulePreviewReload(force) {
    if (!$iframe.length) return;
    window.clearTimeout(previewTimer);
    previewTimer = window.setTimeout(function() {
      reloadPreview(force);
    }, 250);
  }

  if ($iframe.length) {
    $iframe.on('load', function() {
      showPreviewLoading(false);
      setPreviewStatus($preview.data('synced-text'), false);
      if (savedScrollY !== null) {
        restoreIframeScroll(savedScrollY);
        savedScrollY = null;
      }
    });

    $('[data-preview-viewport]').on('click', function() {
      var viewport = $(this).data('preview-viewport');
      $('[data-preview-viewport]').removeClass('active');
      $(this).addClass('active');
      $stage.removeClass('is-desktop is-tablet is-mobile').addClass('is-' + viewport);
    });

    $('[data-preview-page]').on('click', function() {
      var pageType = $(this).data('preview-page');
      var targetUrl = pageType === 'inner' ? $preview.data('inner-url') : $preview.data('home-url');
      if (!targetUrl) return;
      $('[data-preview-page]').removeClass('active');
      $(this).addClass('active');
      savedScrollY = 0;
      showPreviewLoading(true);
      $iframe.attr('src', targetUrl);
      if ($externalLink.length) {
        $externalLink.attr('href', targetUrl.replace(/[?&]weby_builder=1(&?)/, function(_, p1) { return p1 ? '?' : ''; }).replace(/\?$/, ''));
      }
    });

    $('#skin-preview-refresh').on('click', function() {
      reloadPreview(true);
    });
  }

  ///// bidirectional builder bridge (Fase 2)
  function sendToIframe(payload) {
    if (!$iframe.length || !$iframe[0].contentWindow) return;
    try {
      $iframe[0].contentWindow.postMessage(payload, window.location.origin);
    } catch (e) {
      // Ignore postMessage failures
    }
  }

  $builder.on('mouseenter', 'li[data-component-id]', function(ev) {
    ev.stopPropagation();
    var id = $(this).attr('data-component-id');
    sendToIframe({ type: 'weby:builder:highlight', id: id });
  }).on('mouseleave', 'li[data-component-id]', function(ev) {
    ev.stopPropagation();
    sendToIframe({ type: 'weby:builder:highlight', id: null });
  });

  var $undoBtn = $('#skin-builder-undo');
  var undoStack = [];
  var isRestoringUndo = false;
  var lastLayoutSnapshot = null;

  function captureLayoutSnapshot() {
    var snapshot = {};
    $builder.find('.order-list[data-place]').each(function() {
      var $list = $(this);
      var place = String($list.data('place'));
      var ids = [];
      $list.children('li[data-component-id]').each(function() {
        ids.push(String($(this).attr('data-component-id')));
      });
      snapshot[place] = ids;
    });
    return snapshot;
  }

  function snapshotEquals(a, b) {
    if (!a || !b) return false;
    var keysA = Object.keys(a);
    var keysB = Object.keys(b);
    if (keysA.length !== keysB.length) return false;
    for (var i = 0; i < keysA.length; i++) {
      var k = keysA[i];
      if (!b[k] || a[k].length !== b[k].length) return false;
      for (var j = 0; j < a[k].length; j++) {
        if (a[k][j] !== b[k][j]) return false;
      }
    }
    return true;
  }

  function updateUndoButton() {
    if (!$undoBtn.length) return;
    var count = undoStack.length;
    var baseLabel = $undoBtn.data('label') || 'Desfazer';
    $undoBtn.prop('disabled', count === 0);
    $undoBtn.find('.undo-label').text(count > 0 ? baseLabel + ' (' + count + ')' : baseLabel);
  }

  function pushUndoSnapshot(snapshot) {
    if (!snapshot || isRestoringUndo) return;
    var current = captureLayoutSnapshot();
    if (snapshotEquals(snapshot, current)) return;
    undoStack.push(snapshot);
    if (undoStack.length > 20) undoStack.shift();
    lastLayoutSnapshot = current;
    updateUndoButton();
  }

  function restoreLayoutSnapshot(snapshot) {
    var sortUrl = $('.maxi_layout').data('sorturl');
    if (!snapshot || !sortUrl) return;
    isRestoringUndo = true;

    var requests = [];
    Object.keys(snapshot).forEach(function(place) {
      var $list = $builder.find('.order-list[data-place="' + place + '"]').first();
      if (!$list.length) return;
      var ids = snapshot[place] || [];
      ids.forEach(function(id) {
        var $item = $builder.find('li[data-component-id="' + id + '"]').first();
        if ($item.length) {
          $item.attr('data-place', place);
          $list.append($item);
        }
      });
      var dataParts = ['place_holder=' + encodeURIComponent(place)];
      ids.forEach(function(id) {
        dataParts.push('sort_sites_component[]=' + encodeURIComponent(id));
      });
      requests.push($.ajax({
        type: 'post',
        url: sortUrl,
        data: dataParts.join('&'),
        dataType: 'script'
      }));
    });

    $.when.apply($, requests).done(function() {
      lastLayoutSnapshot = captureLayoutSnapshot();
      setPreviewStatus($undoBtn.data('done-text') || 'Alteração desfeita.', false);
      syncMultiLevelHeights();
      schedulePreviewReload(true);
    }).fail(function() {
      setPreviewStatus($builder.data('sort-error') || 'Erro ao desfazer ordem.', true);
    }).always(function() {
      isRestoringUndo = false;
      updateUndoButton();
    });
  }

  if ($builder.length) {
    lastLayoutSnapshot = captureLayoutSnapshot();
  }

  if ($undoBtn.length) {
    $undoBtn.on('click', function() {
      if (!undoStack.length || isRestoringUndo) return;
      var prev = undoStack.pop();
      updateUndoButton();
      restoreLayoutSnapshot(prev);
    });
  }

  function persistOrderForList($list, previousSnapshot) {
    var sortUrl = $('.maxi_layout').data('sorturl');
    if (!$list.length || !sortUrl) return;
    $.ajax({
      type: 'post',
      data: 'place_holder=' + encodeURIComponent($list.data('place')) + '&' + $list.sortable('serialize'),
      dataType: 'script',
      success: function() {
        pushUndoSnapshot(previousSnapshot);
        schedulePreviewReload(false);
      },
      error: function() {
        setPreviewStatus($builder.data('sort-error') || 'Erro ao salvar ordem.', true);
      },
      url: sortUrl
    });
  }

  window.addEventListener('message', function(ev) {
    if (ev.origin !== window.location.origin || !ev.data || typeof ev.data !== 'object') return;
    var msg = ev.data;
    if (!msg.id && msg.type !== 'weby:builder:hover' && msg.type !== 'weby:builder:drop-reorder') return;

    if (msg.type === 'weby:builder:hover') {
      $builder.find('li.is-builder-hover').removeClass('is-builder-hover');
      if (msg.id) {
        $builder.find('li[data-component-id="' + msg.id + '"]').addClass('is-builder-hover');
      }
    } else if (msg.type === 'weby:builder:edit' && msg.id) {
      var $item = $builder.find('li[data-component-id="' + msg.id + '"]').first();
      var $editLink = $item.find('> .component-ctrl .widget-edit').first();
      if ($editLink.length) {
        $item.addClass('is-builder-active');
        openComponentDrawer($editLink.attr('href'), $editLink.text().trim(), msg.id);
      }
    } else if (msg.type === 'weby:builder:drop-reorder' && msg.draggedId && msg.targetId) {
      var $dragged = $builder.find('li[data-component-id="' + msg.draggedId + '"]').first();
      var $target = $builder.find('li[data-component-id="' + msg.targetId + '"]').first();
      if (!$dragged.length || !$target.length || $dragged[0] === $target[0]) return;
      if ($.contains($dragged[0], $target[0])) return;

      var beforeSnapshot = captureLayoutSnapshot();
      var $targetList = $target.parent('.order-list');
      if (!$targetList.length) return;

      if (msg.position === 'before') {
        $dragged.insertBefore($target);
      } else {
        $dragged.insertAfter($target);
      }
      $dragged.attr('data-place', String($targetList.data('place')));
      syncMultiLevelHeights();
      persistOrderForList($targetList, beforeSnapshot);
    }
  });

  ///// component editor drawer (Fase 2)
  var $drawer = $('#component-editor-drawer');
  var $drawerBackdrop = $('#component-drawer-backdrop');
  var $drawerBody = $('#component-drawer-body');
  var $drawerTitle = $('#component-drawer-title');
  var lastDrawerTrigger = null;

  function destroyDrawerRichEditors() {
    if (window.webyDestroyTinymce && $drawerBody.length) {
      window.webyDestroyTinymce($drawerBody);
    }
    if ($drawer.length) {
      $drawer.removeClass('has-rich-editor');
    }
  }

  function initDrawerRichEditors() {
    if (!$drawerBody.length) return;
    var hasRichEditor = $drawerBody.find('textarea.mceAdvance, textarea.mceSimple').length > 0;
    if ($drawer.length) {
      $drawer.toggleClass('has-rich-editor', hasRichEditor);
    }
    if (hasRichEditor && window.webyInitTinymce) {
      window.webyInitTinymce($drawerBody);
    }

    var $extendedCheckbox = $drawerBody.find('#menu_accessibility_component_extended_accessibility');
    if ($extendedCheckbox.length) {
      var $extendedFields = $drawerBody.find('.extended_fields');
      $extendedFields.toggle($extendedCheckbox.is(':checked'));
    }
  }

  function closeComponentDrawer() {
    if (!$drawer.length) return;
    destroyDrawerRichEditors();
    $drawer.removeClass('is-open').attr('aria-hidden', 'true');
    $drawerBackdrop.attr('hidden', 'hidden');
    $builder.find('li.is-builder-active').removeClass('is-builder-active');
    sendToIframe({ type: 'weby:builder:highlight', id: null });
    if (lastDrawerTrigger && typeof lastDrawerTrigger.focus === 'function') {
      lastDrawerTrigger.focus();
      lastDrawerTrigger = null;
    }
  }

  function updateSidebarItemFromResponse(data) {
    if (!data || !data.id) return;
    var $item = $builder.find('li[data-component-id="' + data.id + '"]');
    if (!$item.length) return;

    $item.toggleClass('deactivated', data.publish === false);
    $item.attr('data-visibility', String(data.visibility || 0));

    var $widgetName = $item.find('> .component-ctrl > .widget-name');
    $widgetName.find('.component-visibility-badge').remove();
    if (Number(data.visibility) === 1) {
      $('<span class="component-visibility-badge is-home"></span>')
        .text($drawer.data('home-label') || 'Home')
        .attr('title', $drawer.data('home-hint') || '')
        .appendTo($widgetName);
    } else if (Number(data.visibility) === 2) {
      $('<span class="component-visibility-badge is-inner"></span>')
        .text($drawer.data('inner-label') || 'Interna')
        .attr('title', $drawer.data('inner-hint') || '')
        .appendTo($widgetName);
    }
  }

  function highlightDrawerPlaceholder() {
    var $placeholder = $drawerBody.find('input#component_place_holder');
    if ($placeholder.length && $placeholder.val()) {
      $drawerBody.find('#mini_layout .clicked').removeClass('clicked');
      $drawerBody.find('#mini_' + $placeholder.val()).addClass('clicked');
    }
  }

  function openComponentDrawer(editUrl, titleText, componentId, triggerEl) {
    if (!$drawer.length || !editUrl) return false;
    lastDrawerTrigger = triggerEl || document.activeElement;
    var sep = editUrl.indexOf('?') === -1 ? '?' : '&';
    var drawerUrl = editUrl + sep + 'drawer=1';

    destroyDrawerRichEditors();
    $drawerTitle.text(titleText || $drawer.data('title') || 'Editar componente');
    $drawerBody.html('<div class="component-drawer-loading"><i class="fa fa-spinner fa-spin" aria-hidden="true"></i> ' + ($drawer.data('loading-text') || 'Carregando...') + '</div>');
    $drawerBackdrop.removeAttr('hidden');
    $drawer.addClass('is-open').attr('aria-hidden', 'false');

    var $closeBtn = $drawer.find('.component-drawer-close');
    if ($closeBtn.length) {
      window.setTimeout(function() { $closeBtn.trigger('focus'); }, 20);
    }

    if (componentId) {
      sendToIframe({ type: 'weby:builder:focus', id: componentId });
    }

    $.ajax({
      url: drawerUrl,
      type: 'GET',
      dataType: 'html',
      success: function(html) {
        destroyDrawerRichEditors();
        $drawerBody.html(html);
        highlightDrawerPlaceholder();
        initDrawerRichEditors();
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
    $builder.on('click', '.widget-edit', function(ev) {
      if (ev.metaKey || ev.ctrlKey || ev.shiftKey) return;
      var $link = $(this);
      var $item = $link.closest('li[data-component-id]');
      var compId = $item.attr('data-component-id');
      $builder.find('li.is-builder-active').removeClass('is-builder-active');
      $item.addClass('is-builder-active');
      if (openComponentDrawer($link.attr('href'), $link.text().trim(), compId, this)) {
        ev.preventDefault();
      }
    });

    $(document).on('click', '[data-dismiss-drawer="true"], #component-drawer-backdrop', function() {
      closeComponentDrawer();
    });

    $(document).on('keydown', function(ev) {
      if (ev.key === 'Escape' && $drawer.hasClass('is-open')) {
        closeComponentDrawer();
      }
    });

    $drawerBody.on('click', '#mini_layout .mini_level > div[id^="mini_"]', function(event) {
      event.stopPropagation();
      var $cell = $(this);
      $drawerBody.find('#mini_layout .clicked').removeClass('clicked');
      $cell.addClass('clicked');
      var id = $cell.attr('id') || '';
      if (id.indexOf('mini_') === 0) {
        $drawerBody.find('input[id$=_place_holder]').val(id.slice(5));
      }
    });

    $drawerBody.on('change', '#menu_accessibility_component_extended_accessibility', function() {
      var $extendedFields = $drawerBody.find('.extended_fields');
      if ($(this).is(':checked')) {
        $extendedFields.slideDown(300);
      } else {
        $extendedFields.slideUp(300);
      }
    });

    $drawerBody.on('submit', 'form', function(ev) {
      ev.preventDefault();
      var $form = $(this);
      if (window.webySyncTinymce) {
        window.webySyncTinymce($form);
      }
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
            updateSidebarItemFromResponse(resp);
            setPreviewStatus($drawer.data('saved-text') || 'Componente salvo!', false);
            closeComponentDrawer();
            schedulePreviewReload(true);
          } else {
            destroyDrawerRichEditors();
            $drawerBody.html(resp);
            highlightDrawerPlaceholder();
            initDrawerRichEditors();
          }
        },
        error: function(xhr) {
          if (xhr.status === 422 && xhr.responseText) {
            destroyDrawerRichEditors();
            $drawerBody.html(xhr.responseText);
            highlightDrawerPlaceholder();
            initDrawerRichEditors();
          } else {
            setPreviewStatus($drawer.data('error-text') || 'Erro ao salvar componente.', true);
            $submit.prop('disabled', false);
          }
        }
      });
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

  ///// components sortable
  var maxLayout = $('.maxi_layout');
  $('.order-list').each(function(){
    var list = $(this);
    list.sortable({
      //axis: 'y',
      dropOnEmpty: true,
      handle: '.handle',
      connectWith: '.order-list',
      forcePlaceholderSize: true,
      forceHelperSize: true,
      placeholder: 'drop-here',
      scrollSensitivity: 30,
      scrollSpeed: 10,
      items: '> li',
      opacity: 0.5,
      scroll: true,
      //tolerance: 'pointer',
      update: function(evt, ui){
        var $currentList = $(this);
        var beforeSnapshot = lastLayoutSnapshot;
        syncMultiLevelHeights();
        $.ajax({
          type: 'post',
          data: 'place_holder='+ $currentList.data('place') +'&'+ $currentList.sortable('serialize'),
          dataType: 'script',
          success: function() {
            if(!ui.sender){ ui.item.effect('pulsate', {times: 1}, 350); }
            pushUndoSnapshot(beforeSnapshot);
            schedulePreviewReload(false);
          },
          error: function() {
            $currentList.sortable('cancel');
            if (ui.sender) { ui.sender.sortable('cancel'); }
            syncMultiLevelHeights();
            setPreviewStatus($builder.data('sort-error') || 'Erro ao salvar ordem.', true);
          },
          url: maxLayout.data('sorturl')
        });
      }
    });
  });

  function syncMultiLevelHeights() {
    if ($builder.hasClass('has-preview') && !$builder.hasClass('is-preview-hidden')) {
      $('.maxi_level.multi').css('height', '');
      return;
    }
    $('.maxi_level.multi').each(function(){
      $(this).attr('style', '');
      var h = $(this).height();
      if(h > 0){
        $(this).css({'height': h});
      }
    });
  }

  syncMultiLevelHeights();

  //// toggle disable ajax
  ///components
  appendToggleHandle('.widget-name > a', 'li');
  $(document).on('ajax:success', '.widget-name > a', function() {
    schedulePreviewReload(false);
  });
  ////styles
  appendToggleHandle('td.publish a', 'tr');
});
