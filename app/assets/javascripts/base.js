//= require jquery
//= require jquery_ujs
//= require moment
//= require moment/pt-br.js
//= require moment/es.js
//= require_self

var WEBY = WEBY || {};
WEBY.viewedPhotoIds = WEBY.viewedPhotoIds || {};

WEBY.extractGridPhoto = function($el, albumTitle){
  return {
    id: $el.data('photo-id'),
    fullUrl: $el.data('full-url') || $el.attr('href'),
    previewUrl: $el.data('preview-url') || $el.find('img').attr('src'),
    thumbUrl: $el.data('thumb-url'),
    title: $el.data('title') || albumTitle || '',
    description: $el.data('description') || '',
    downloadUrl: $el.data('download-url') || '#',
    viewUrl: $el.data('view-url') || '',
    views: $el.data('views') || 0,
    categories: $el.data('categories') ? $el.data('categories').toString().split(', ') : []
  };
};

WEBY.readAlbumManifestPhotos = function(){
  if (WEBY._cachedAlbumPhotos) return WEBY._cachedAlbumPhotos;
  var $manifest = $('#album-all-photos-data');
  if ($manifest.length && $manifest.text().trim() !== '') {
    try {
      WEBY._cachedAlbumPhotos = JSON.parse($manifest.text());
      return WEBY._cachedAlbumPhotos;
    } catch(err) {
      return null;
    }
  }
  return null;
};

WEBY.toggleContrast = function(){
  var flag = localStorage.getItem('contrast') == 1 ? 0 : 1;
  localStorage.setItem('contrast', flag);
  /// save on users preferences
  var user = $('.user-avatar');
  if (user.length > 0) {
    $.post(user.data('pref'), {contrast: flag}, function(data){
      if(data.ok){
        //ok
      }else{
        //do something
      }
    });
  }
};

WEBY.checkContrast = function(){
  var cont = $('.contrast-css');
  if (cont.length > 0){
    if (cont.hasClass('active')) { ///if active class is present, it means contrast was set on backend
      localStorage.setItem('contrast', 1);
    }
  }
}

WEBY.applyContrast = function(){
  var flag = localStorage.getItem('contrast');
  var cont = $('.contrast-css');
  if (flag != 1) {
    if (cont.length > 0) cont.removeClass('active').attr('href', '');
    $('body').removeClass('contrast-mode');
    $('.toggle-contrast').each(function(){
      if ($(this).data('original-title')) $(this).attr('title', $(this).data('original-title'));
    });
  } else {
    if (cont.length > 0) cont.attr('href', cont.data('src')).addClass('active');
    $('body').addClass('contrast-mode');
    $('.toggle-contrast').each(function(){
      if ($(this).data('alt-title')) $(this).data('original-title', $(this).attr('title')).attr('title', $(this).data('alt-title'));
    });
  }
  /// contrast images
  $('[data-contrast-src]').each(function(){
    var $this = $(this);
    if (flag != 1) {
      if ($this.data('original-src')) $this.attr('src', $this.data('original-src'));
    } else {
      $this.data('original-src', $this.attr('src'));
      $this.attr('src', $this.data('contrast-src'));
    }
  });
};

WEBY.initAlbumPhoto = function(elem, photosData, initialIdx){
  var $overlay = $(elem);
  var $stage = $overlay.find('.photo-stage, .photo-viewer-photo');
  var $frame = $stage.find('.photo-stage-frame');
  var $backdrop = $overlay.find('.photo-viewer-backdrop');
  var $counter = $overlay.find('.photo-counter-badge');
  var $title = $overlay.find('.photo-album-title');
  var $downloadBtn = $overlay.find('.download-btn');
  var $zoomBtn = $overlay.find('.zoom-btn');
  var $caption = $overlay.find('.photo-viewer-caption');

  if (!$frame.length) {
    var $existingImg = $stage.find('img');
    var existingSrc = $existingImg.attr('src') || '';
    var existingAlt = $existingImg.attr('alt') || '';
    $stage.empty().append(
      '<div class="photo-stage-frame">' +
        '<img class="viewer-img" src="' + existingSrc + '" alt="' + $('<div>').text(existingAlt).html() + '" draggable="false" />' +
      '</div>'
    );
    $frame = $stage.find('.photo-stage-frame');
  }

  var $img = $frame.find('img.viewer-img');

  var photos = photosData || WEBY.readAlbumManifestPhotos();
  if (!photos) {
    var $overlayManifest = $overlay.find('.album-photos-manifest');
    if ($overlayManifest.length && $overlayManifest.text().trim() !== '') {
      try { photos = JSON.parse($overlayManifest.text()); } catch(e) { photos = null; }
    }
  }
  if (!photos && $('.modern-photos-grid .photo-card-link').length > 0) {
    photos = [];
    var albumTitle = $('.modern-photos-grid').data('album-title') || '';
    $('.modern-photos-grid .photo-card-link').each(function(){
      photos.push(WEBY.extractGridPhoto($(this), albumTitle));
    });
  }

  var currentIndex = (typeof initialIdx === 'number') ? initialIdx : 0;
  if (photos && typeof initialIdx !== 'number') {
    var curPhotoId = $stage.data('photo-id');
    for (var i = 0; i < photos.length; i++) {
      if (photos[i].id == curPhotoId) {
        currentIndex = i;
        break;
      }
    }
  }

  var isZoomed = false;
  var zoomScale = 2.1;
  var panX = 0, panY = 0;
  var startPanX = 0, startPanY = 0;
  var isDragging = false;
  var didMove = false;
  var startX = 0, startY = 0;
  var deltaX = 0, deltaY = 0;
  var startTime = 0;
  var swipeDirection = null;
  var isClosing = false;
  var isAnimating = false;

  function resetZoom() {
    isZoomed = false;
    panX = 0;
    panY = 0;
    $zoomBtn.html('<i class="fa fa-search-plus"></i>').attr('title', 'Ampliar');
    $stage.removeClass('is-zoomed');
    $img.css({
      transition: 'transform 0.22s cubic-bezier(0.16, 1, 0.3, 1)',
      transform: 'translate3d(0, 0, 0) scale(1)'
    });
  }

  function toggleZoom() {
    isZoomed = !isZoomed;
    if (isZoomed) {
      $zoomBtn.html('<i class="fa fa-search-minus"></i>').attr('title', 'Reduzir');
      $stage.addClass('is-zoomed');
      panX = 0;
      panY = 0;
      $img.css({
        transition: 'transform 0.24s cubic-bezier(0.16, 1, 0.3, 1)',
        transform: 'translate3d(0, 0, 0) scale(' + zoomScale + ')'
      });
    } else {
      resetZoom();
    }
  }

  function preloadAdjacent(idx) {
    if (!photos) return;
    if (photos[idx + 1]) new Image().src = photos[idx + 1].previewUrl || photos[idx + 1].fullUrl;
    if (photos[idx - 1]) new Image().src = photos[idx - 1].previewUrl || photos[idx - 1].fullUrl;
  }

  function updateMeta(idx) {
    if (!photos || photos.length === 0) return;
    var photo = photos[idx];

    if ($counter.length) $counter.text((idx + 1) + ' / ' + photos.length);
    if (photo.title && $title.length) $title.text(photo.title);
    if (photo.downloadUrl && $downloadBtn.length) $downloadBtn.attr('href', photo.downloadUrl);

    if ($caption.length) {
      var $desc = $caption.find('.caption-description');
      if (photo.description && photo.description.trim() !== '') {
        if ($desc.length) $desc.text(photo.description).show();
        else $caption.prepend('<div class="caption-description">' + $('<div>').text(photo.description).html() + '</div>');
      } else {
        $desc.hide();
      }

      var $views = $caption.find('.views-count');
      if (photo.views !== undefined && $views.length) {
        $views.text(photo.views);
      }

      var $cats = $caption.find('.caption-categories');
      if (photo.categories && photo.categories.length) {
        var pills = photo.categories.filter(Boolean).map(function(c){
          return '<span class="cat-pill">' + $('<div>').text(c).html() + '</span>';
        }).join('');
        $cats.html(pills).show();
      } else {
        $cats.empty().hide();
      }
    }

    $overlay.find('.ctrl-prev').toggleClass('disabled', idx === 0);
    $overlay.find('.ctrl-next').toggleClass('disabled', idx === photos.length - 1);
  }

  function registerPhotoView(idx) {
    if (!photos || !photos[idx]) return;
    var photo = photos[idx];
    if (!photo.viewUrl || WEBY.viewedPhotoIds[photo.id]) return;
    WEBY.viewedPhotoIds[photo.id] = true;

    var csrfToken = $('meta[name="csrf-token"]').attr('content');
    $.ajax({
      url: photo.viewUrl,
      type: 'POST',
      dataType: 'json',
      headers: csrfToken ? { 'X-CSRF-Token': csrfToken } : {}
    }).done(function(res){
      if (res && typeof res.views === 'number') {
        photo.views = res.views;
        if (currentIndex === idx) {
          $caption.find('.views-count').text(res.views);
        }
        var $cardLink = $('.modern-photos-grid .photo-card-link[data-photo-id="' + photo.id + '"]');
        $cardLink.data('views', res.views);
        $cardLink.find('.card-views-count').text(res.views);
      }
    });
  }

  function loadImageForIndex(idx) {
    var photo = photos[idx];
    $img.attr('src', photo.previewUrl || photo.fullUrl);
    $img.attr('alt', photo.description || photo.title || '');
    if (photo.fullUrl && photo.fullUrl !== photo.previewUrl) {
      var highRes = new Image();
      highRes.onload = function(){
        if (currentIndex === idx) $img.attr('src', photo.fullUrl);
      };
      highRes.src = photo.fullUrl;
    }
    preloadAdjacent(idx);
    registerPhotoView(idx);
  }

  function transitionTo(targetIdx, direction) {
    if (!photos || photos.length === 0) return;
    if (isAnimating || targetIdx === currentIndex) return;
    if (targetIdx < 0 || targetIdx >= photos.length) return;

    resetZoom();
    isAnimating = true;
    currentIndex = targetIdx;
    updateMeta(currentIndex);

    var outOffset = (direction === 'next') ? '-24px' : '24px';
    var inOffset = (direction === 'next') ? '24px' : '-24px';

    $frame.css({
      transition: 'transform 0.14s ease-out, opacity 0.14s ease-out',
      transform: 'translate3d(' + outOffset + ', 0, 0)',
      opacity: 0
    });

    setTimeout(function(){
      loadImageForIndex(currentIndex);
      $frame.css({
        transition: 'none',
        transform: 'translate3d(' + inOffset + ', 0, 0)',
        opacity: 0
      });
      if ($frame[0]) $frame[0].offsetHeight;
      $frame.css({
        transition: 'transform 0.2s cubic-bezier(0.16, 1, 0.3, 1), opacity 0.2s ease',
        transform: 'translate3d(0, 0, 0)',
        opacity: 1
      });
      setTimeout(function(){ isAnimating = false; }, 210);
    }, 145);
  }

  function closeViewer() {
    if (isClosing) return;
    isClosing = true;
    $(document).off('.photoViewerDrag');
    $(document).off('keydown.photoViewer');
    $overlay.fadeOut(180, function(){
      $overlay.remove();
      $('body').css({overflow: ''});
    });
  }

  function onGestureStart(e) {
    if (isClosing || isAnimating) return;
    if (e.type === 'mousedown' && e.which !== 1) return;
    var touch = e.touches ? e.touches[0] : e;
    startX = touch.clientX;
    startY = touch.clientY;
    deltaX = 0;
    deltaY = 0;
    startTime = Date.now();
    isDragging = true;
    didMove = false;
    swipeDirection = null;
    if (isZoomed) {
      startPanX = panX;
      startPanY = panY;
    }
  }

  function onGestureMove(e) {
    if (!isDragging || isClosing || isAnimating) return;
    var touch = e.touches ? e.touches[0] : e;
    deltaX = touch.clientX - startX;
    deltaY = touch.clientY - startY;
    if (Math.abs(deltaX) > 6 || Math.abs(deltaY) > 6) didMove = true;

    if (isZoomed) {
      if (e.cancelable) e.preventDefault();
      panX = startPanX + deltaX;
      panY = startPanY + deltaY;
      $img.css({
        transition: 'none',
        transform: 'translate3d(' + panX + 'px, ' + panY + 'px, 0) scale(' + zoomScale + ')'
      });
      return;
    }

    if (!e.touches) return;

    if (!swipeDirection && (Math.abs(deltaX) > 8 || Math.abs(deltaY) > 8)) {
      swipeDirection = (Math.abs(deltaX) > Math.abs(deltaY)) ? 'horizontal' : 'vertical';
    }

    if (swipeDirection === 'horizontal') {
      if (e.cancelable) e.preventDefault();
      $frame.css({
        transition: 'none',
        transform: 'translate3d(' + (deltaX * 0.45) + 'px, 0, 0)'
      });
    } else if (swipeDirection === 'vertical') {
      if (e.cancelable) e.preventDefault();
      var progress = Math.min(Math.abs(deltaY) / 300, 0.8);
      $frame.css({
        transition: 'none',
        transform: 'translate3d(0, ' + deltaY + 'px, 0) scale(' + (1 - progress * 0.15) + ')'
      });
      $backdrop.css('opacity', Math.max(0.2, 1 - progress));
    }
  }

  function onGestureEnd(e) {
    if (!isDragging) return;
    isDragging = false;
    var duration = Date.now() - startTime;
    var vx = Math.abs(deltaX) / Math.max(duration, 1);
    var vy = Math.abs(deltaY) / Math.max(duration, 1);

    if (!didMove && duration < 300) {
      if ($(e.target).closest('img.viewer-img').length) {
        toggleZoom();
      }
      return;
    }

    if (isZoomed || isAnimating) return;

    if (swipeDirection === 'horizontal') {
      if ((deltaX < -50 || (deltaX < -25 && vx > 0.35)) && currentIndex < photos.length - 1) {
        transitionTo(currentIndex + 1, 'next');
      } else if ((deltaX > 50 || (deltaX > 25 && vx > 0.35)) && currentIndex > 0) {
        transitionTo(currentIndex - 1, 'prev');
      } else {
        $frame.css({ transition: 'transform 0.2s ease', transform: 'translate3d(0, 0, 0)' });
      }
    } else if (swipeDirection === 'vertical') {
      if (Math.abs(deltaY) > 80 || (Math.abs(deltaY) > 35 && vy > 0.35)) {
        closeViewer();
      } else {
        $frame.css({ transition: 'transform 0.2s ease', transform: 'translate3d(0, 0, 0)' });
        $backdrop.css({ transition: 'opacity 0.2s ease', opacity: '' });
      }
    }
  }

  $stage.on('touchstart', onGestureStart);
  $stage.on('touchmove', onGestureMove);
  $stage.on('touchend touchcancel', onGestureEnd);
  $stage.on('mousedown', onGestureStart);
  $(document).on('mousemove.photoViewerDrag', onGestureMove);
  $(document).on('mouseup.photoViewerDrag', onGestureEnd);

  $overlay.on('click', '.close, .back-btn', function(e){
    e.preventDefault();
    closeViewer();
  });

  $zoomBtn.on('click', function(e){
    e.preventDefault();
    toggleZoom();
  });

  $overlay.on('click', '.ctrl-prev a, .nav-prev', function(e){
    e.preventDefault();
    if (photos && currentIndex > 0) transitionTo(currentIndex - 1, 'prev');
  });

  $overlay.on('click', '.ctrl-next a, .nav-next', function(e){
    e.preventDefault();
    if (photos && currentIndex < photos.length - 1) transitionTo(currentIndex + 1, 'next');
  });

  $backdrop.on('click', function(){
    closeViewer();
  });

  $(document).off('keydown.photoViewer').on('keydown.photoViewer', function(e){
    if (e.key === 'Escape' || e.keyCode === 27) {
      closeViewer();
    } else if (e.key === 'ArrowLeft' || e.keyCode === 37) {
      if (photos && currentIndex > 0) transitionTo(currentIndex - 1, 'prev');
    } else if (e.key === 'ArrowRight' || e.keyCode === 39) {
      if (photos && currentIndex < photos.length - 1) transitionTo(currentIndex + 1, 'next');
    }
  });

  $overlay.on('remove', function(){
    $(document).off('.photoViewerDrag');
    $(document).off('keydown.photoViewer');
  });

  if (photos && photos.length > 0) {
    updateMeta(currentIndex);
    loadImageForIndex(currentIndex);
  }
};

WEBY.openUnsplashViewer = function(photos, initialIdx){
  if (!photos || photos.length === 0) return;
  initialIdx = initialIdx || 0;
  var currentPhoto = photos[initialIdx];

  $('.photo-viewer-overlay').remove();

  var html = [
    '<div class="photo-viewer-overlay unsplash-viewer" role="dialog" aria-modal="true">',
      '<div class="photo-viewer-backdrop"></div>',
      '<button type="button" class="viewer-outside-close close" title="Fechar" aria-label="Fechar">',
        '<i class="fa fa-times"></i>',
      '</button>',
      '<div class="ctrl ctrl-prev' + (initialIdx === 0 ? ' disabled' : '') + '">',
        '<a href="#" class="nav-arrow nav-prev" title="Foto anterior" aria-label="Anterior">',
          '<i class="fa fa-chevron-left"></i>',
        '</a>',
      '</div>',
      '<div class="ctrl ctrl-next' + (initialIdx === (photos.length - 1) ? ' disabled' : '') + '">',
        '<a href="#" class="nav-arrow nav-next" title="Próxima foto" aria-label="Próxima">',
          '<i class="fa fa-chevron-right"></i>',
        '</a>',
      '</div>',
      '<div class="photo-viewer">',
        '<div class="photo-viewer-header">',
          '<div class="photo-viewer-meta">',
            '<button type="button" class="action-btn back-btn close" title="Voltar" aria-label="Voltar">',
              '<i class="fa fa-arrow-left"></i>',
            '</button>',
            '<div class="photo-viewer-title-group">',
              '<span class="photo-album-title">' + $('<div>').text(currentPhoto.title || '').html() + '</span>',
              '<span class="photo-counter-badge">' + (initialIdx + 1) + ' / ' + photos.length + '</span>',
            '</div>',
          '</div>',
          '<div class="photo-viewer-actions">',
            '<button type="button" class="action-btn zoom-btn" title="Ampliar / Reduzir" aria-label="Ampliar">',
              '<i class="fa fa-search-plus"></i>',
            '</button>',
            '<a class="action-btn download-btn" title="Baixar imagem original" href="' + (currentPhoto.downloadUrl || '#') + '" download>',
              '<i class="fa fa-download"></i> <span class="download-text">Baixar</span>',
            '</a>',
            '<button type="button" class="action-btn close-btn close" title="Fechar" aria-label="Fechar">',
              '<i class="fa fa-times"></i>',
            '</button>',
          '</div>',
        '</div>',
        '<div class="photo-viewer-content">',
          '<div class="photo-stage photo-viewer-photo">',
            '<div class="photo-stage-frame">',
              '<img class="viewer-img" src="' + (currentPhoto.previewUrl || currentPhoto.fullUrl) + '" alt="' + $('<div>').text(currentPhoto.description || currentPhoto.title || '').html() + '" draggable="false" />',
            '</div>',
          '</div>',
        '</div>',
        '<div class="photo-viewer-caption">',
          (currentPhoto.description ? '<div class="caption-description">' + $('<div>').text(currentPhoto.description).html() + '</div>' : '<div class="caption-description" style="display:none;"></div>'),
          '<div class="caption-footer">',
            '<div class="caption-categories"></div>',
            '<div class="caption-views"><i class="fa fa-eye"></i> <span class="views-count">' + (currentPhoto.views || 0) + '</span></div>',
          '</div>',
        '</div>',
      '</div>',
    '</div>'
  ].join('');

  var $overlay = $(html);
  $('body').append($overlay).css({overflow: 'hidden'});

  WEBY.initAlbumPhoto($overlay, photos, initialIdx);
};

WEBY.openGooglePhotosViewer = WEBY.openUnsplashViewer;

////doc ready

$(document).ready(function(){
  moment.locale($('html').attr('lang'));

  //// search tab
  $('.search-result-tabs').on('click', '.result-tab', function(){
    const parent = $(this).closest('.search-result-tabs');
    const panels = parent.siblings('.result-panel');
    parent.find('.result-tab').removeClass('active');
    panels.removeClass('active');
    $(this).addClass('active');
    panels.filter($(this).attr('href')).addClass('active');
    return false;
  });


  //// Alerts on front end
  var alert = $('.flash-alert');

  if (alert.length > 0) {
    alert.addClass('visible');
    setTimeout(function(){
      alert.removeClass('visible');
    }, 5000);
  }

  $('.toggle-contrast').click(function(){
    WEBY.toggleContrast();
    WEBY.applyContrast();
    return false;
  });
  ///init
  WEBY.checkContrast();
  WEBY.applyContrast();

  $('.newtab-links iframe').each(function(){
    $(this).on('load', function(ev){
      const doc = this.contentDocument ? this.contentDocument : this.contentWindow.document;
      $(doc).find('a').attr('target', '_blank');
    });
  });

  $('.open-full-modal').click(function(e){
    e.preventDefault();
    if ($('.full-modal').is('.open')) {
      $('.full-modal').removeClass('open');
      $('body').css({overflow: ''});
    } else {
      $('.full-modal').addClass('open');
      $('body').css({overflow: 'hidden'});
    }
  });
  $('.close-full-modal, .full-modal').click(function(ev){
    if ($(ev.target).hasClass('close-full-modal') || $(ev.target).hasClass('full-modal')){
      $('.full-modal').removeClass('open');
      $('body').css({overflow: ''});
    }
  });

  $(document).on('click', '.album-hero-cover-trigger', function(e){
    e.preventDefault();
    var photos = WEBY.readAlbumManifestPhotos();
    if (photos && photos.length > 0) {
      WEBY.openUnsplashViewer(photos, 0);
    } else {
      $('.modern-photos-grid .photo-card-link').first().trigger('click');
    }
  });

  // Intercepta cliques na grade de fotos para abrir o visualizador estilo Unsplash instantaneamente
  $(document).on('click', '.modern-photos-grid .photo-card-link', function(e){
    e.preventDefault();
    e.stopPropagation();

    var $link = $(this);
    var clickedPhotoId = $link.data('photo-id');
    var photos = WEBY.readAlbumManifestPhotos();
    var clickedIdx = 0;

    if (photos && photos.length > 0) {
      if (clickedPhotoId) {
        for (var i = 0; i < photos.length; i++) {
          if (photos[i].id == clickedPhotoId) {
            clickedIdx = i;
            break;
          }
        }
      }
    } else {
      var $grid = $link.closest('.modern-photos-grid');
      var albumTitle = $grid.data('album-title') || '';
      photos = [];
      clickedIdx = $link.data('index');
      if (typeof clickedIdx !== 'number') clickedIdx = 0;

      $grid.find('.photo-card-link').each(function(){
        photos.push(WEBY.extractGridPhoto($(this), albumTitle));
      });
    }

    WEBY.openUnsplashViewer(photos, clickedIdx);
  });

  // Async album ZIP download trigger and status polling
  $(document).on('click', '.album-download-btn', function(e){
    e.preventDefault();
    var $btn = $(this);
    if ($btn.prop('disabled') || $btn.hasClass('is-loading')) return;

    var prepareUrl = $btn.data('prepareUrl');
    var statusUrl = $btn.data('statusUrl');
    if (!prepareUrl || !statusUrl) return;

    var idleLabel = $btn.data('idleLabel') || 'Baixar Álbum';
    var preparingLabel = $btn.data('preparingLabel') || 'Preparando ZIP...';
    var readyLabel = $btn.data('readyLabel') || 'Download iniciado!';
    var errorLabel = $btn.data('errorLabel') || 'Erro ao preparar ZIP. Tentar novamente';
    var csrfToken = $('meta[name="csrf-token"]').attr('content');
    var pollAttempts = 0;
    var maxPollAttempts = 90;

    function setBtnState(loading, iconClass, labelText) {
      $btn.prop('disabled', loading).toggleClass('is-loading', loading);
      $btn.find('i.fa').attr('class', 'fa ' + iconClass);
      $btn.find('.album-download-label').text(labelText);
    }

    function finishReady(downloadUrl) {
      setBtnState(false, 'fa-check', readyLabel);
      window.location.assign(downloadUrl);
      setTimeout(function(){
        setBtnState(false, 'fa-download', idleLabel);
      }, 2500);
    }

    function failState() {
      setBtnState(false, 'fa-exclamation-triangle', errorLabel);
    }

    function pollStatus() {
      pollAttempts += 1;
      if (pollAttempts > maxPollAttempts) {
        failState();
        return;
      }

      $.ajax({
        url: statusUrl,
        type: 'GET',
        dataType: 'json'
      }).done(function(res){
        if (res && res.status === 'ready' && res.download_url) {
          finishReady(res.download_url);
        } else if (res && res.status === 'failed') {
          failState();
        } else {
          setTimeout(pollStatus, 2000);
        }
      }).fail(failState);
    }

    setBtnState(true, 'fa-spinner fa-spin', preparingLabel);

    $.ajax({
      url: prepareUrl,
      type: 'POST',
      dataType: 'json',
      headers: csrfToken ? { 'X-CSRF-Token': csrfToken } : {}
    }).done(function(res){
      if (res && res.status === 'ready' && res.download_url) {
        finishReady(res.download_url);
      } else if (res && res.status === 'failed') {
        failState();
      } else {
        setTimeout(pollStatus, 1500);
      }
    }).fail(failState);
  });
});
