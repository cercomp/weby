//= require jquery-ui/widget
//= require fileupload/jquery.iframe-transport
//= require fileupload/jquery.fileupload
//= require_self
$(function () {
  $('.repo-template').insertAfter($('form.new_album_photo'));
  setTimeout(function() {
    check_uploads();
  }, 100);
  const MAX_CONCURRENT_UPLOADS = 4;
  let uploadQueue = [];
  let activeUploads = 0;
  const directUploader = (typeof window.WebyUploader === 'function')
    ? new window.WebyUploader({ scope: 'album', maxConcurrent: MAX_CONCURRENT_UPLOADS })
    : null;

  function revokePreviewUrl($container) {
    const objectUrl = $container && $container.data('previewObjectUrl');
    if (objectUrl && typeof URL !== 'undefined' && URL.revokeObjectURL) {
      URL.revokeObjectURL(objectUrl);
      $container.removeData('previewObjectUrl');
    }
  }

  function handleAlbumUploadDone($repoItem, result) {
    if (result && result.errors) {
      handleFail($repoItem, result.errors);
      return;
    }
    $repoItem.remove();
    let html = $(result.html);
    html.find('.status').html('<span class="label label-success">' + result.message + '</span>');
    let container = $('<div class="' + $('.repo-template')[0].className + '"></div>');
    container.removeClass('repo-template').addClass('repo-item uploaded-in-session');
    container.attr('data-upload-time', Date.now());
    $('#current-photos').append(container.html(html));
    check_uploads();
  }

  function finishAlbumUploadItem($item) {
    let $msg = $item.find('.status');
    $msg.removeClass('loading');
    revokePreviewUrl($item);
    activeUploads = Math.max(0, activeUploads - 1);
    processUploadQueue();
    check_uploads();
  }

  function processUploadQueue() {
    while (activeUploads < MAX_CONCURRENT_UPLOADS && uploadQueue.length > 0) {
      const $item = uploadQueue.shift();
      if (!$item || !document.body.contains($item[0])) {
        continue;
      }
      const dataObj = $item.data('dataobj');
      if (!dataObj) {
        continue;
      }
      activeUploads++;
      sendAlbumItem($item, dataObj);
    }
    if (activeUploads === 0 && uploadQueue.length === 0) {
      switch_disable_text(false);
    }
  }

  function sendAlbumItem($item, dataObj) {
    const file = dataObj.files && dataObj.files[0];
    const statusEl = $item.find('.status')[0];

    if (!directUploader || !file) {
      dataObj.formData = { "album_photo[description]": $item.find('#album_photo_description').val() };
      dataObj.submit();
      return;
    }

    directUploader.uploadFile(file, function (pct) {
      if (window.WebyUploader && window.WebyUploader.renderProgress) {
        window.WebyUploader.renderProgress(statusEl, pct);
      }
    }).then(function (result) {
      if (!result || result.mode === 'fallback_form') {
        dataObj.formData = { "album_photo[description]": $item.find('#album_photo_description').val() };
        dataObj.submit();
        return;
      }

      const actionUrl = $('form.new_album_photo').prop('action') + '.json';
      return directUploader.postJson(
        actionUrl,
        {
          direct_upload_key: result.key,
          album_photo: {
            description: $item.find('#album_photo_description').val()
          }
        },
        'Erro ao registrar foto no álbum.'
      ).then(function (data) {
        handleAlbumUploadDone($item, data);
        finishAlbumUploadItem($item);
      });
    }).catch(function (err) {
      handleFail($item, [(err && err.message) || 'Erro ao enviar a foto. Tente novamente.']);
      finishAlbumUploadItem($item);
    });
  }

  $('#upload-preview').on('click', '.close', function(){
    const $item = $(this).parents('.closeable');
    revokePreviewUrl($item);
    $item.fadeOut(function(){
      $(this).remove();
      check_uploads();
    })
  });
  $('#current-photos').on('click', '.close', function(e){
    e.preventDefault();
    let $photoElement = $(this).closest('.album-photo');

    if ($photoElement.hasClass('marked-for-deletion')) {
      $photoElement.removeClass('marked-for-deletion');
      $photoElement.find('.deletion-overlay').remove();
    } else {
      $photoElement.addClass('marked-for-deletion');
      $photoElement.append('<div class="deletion-overlay">MARCADA PARA EXCLUSÃO</div>');
    }
  });
  $('#current-photos').on('ajax:success', '.edit_album_photo', function(e, data, status, xhr) {
    $(this).find('.save-btn').addClass('hide');
  }).on('ajax:error', '.edit_album_photo', function(e, xhr, status, error) {
    console.log(error);
  });

  $('#current-photos').on('keyup', '[name="album_photo[description]"]', function(e){
    let form = $(this).closest('form')
    form.find('.save-btn').removeClass('hide');
    form.find('.status').text(null)
  });

  $('#current-photos').on('click', '.make-cover', function(e){
    let $item = $(this).closest('.album-photo');
    let $form = $item.find('form');
    $.post($form.attr('action'), {make_cover: true, _method: 'patch'}, function(data){
      $('.is-cover').remove()
      $item.replaceWith(data.html);
      $('#album_cover_photo_attributes_id').val(data.photo_album.id);
      $('.cover-preview img').attr('src', $(data.html).find('img.preview').attr('src'));
      $('.cover-preview-cont').removeClass('hide');
      $('.cover-preview-cont .file-name').text(data.photo_album.image_file_name);
      check_uploads();
    }, 'json');
    return false;
  });

  function check_uploads() {
    const previewCount = $('#upload-preview .repo-item:not(.repo-template):visible').length;
    const currentPhotosCount = $('#current-photos .repo-item:visible').length;
    const maxPhotosPerUpload = 100;

    FlashMsg.clear();

    updatePhotosCounter(previewCount, currentPhotosCount, maxPhotosPerUpload);

    if (previewCount > 0) {
      console.log('Has items in preview');
      if (previewCount > maxPhotosPerUpload) {
        FlashMsg.error([`É possível fazer o upload de até ${maxPhotosPerUpload} fotos por vez. Você selecionou ${previewCount} foto(s). Por favor, remova ${previewCount - maxPhotosPerUpload} foto(s).`], '#tab-photos');
        $('form.new_album_photo .form-actions').addClass('hide');
      } else {
        console.log('Within limit, showing submit button');
        $('form.new_album_photo .form-actions').removeClass('hide');
      }
    } else {
      console.log('No items in preview, hiding submit button');
      $('form.new_album_photo .form-actions').addClass('hide');
    }

    return previewCount <= maxPhotosPerUpload;
  }

  function updatePhotosCounter(previewCount, currentPhotosCount, maxPhotosPerUpload) {
    let $counter = $('#photos-counter');
    if ($counter.length === 0) {
      $counter = $('<div id="photos-counter" class="photos-counter-banner"></div>');
      $('#upload-preview').before($counter);
    }

    $counter.removeClass('is-error is-ok is-empty');
    if (previewCount > 0) {
      let message = `Fotos selecionadas para upload: ${previewCount}`;
      if (previewCount > maxPhotosPerUpload) {
        message += ` <span class="photos-counter-status is-error">(Limite por upload: ${maxPhotosPerUpload})</span>`;
        $counter.addClass('is-error');
      } else {
        message += ` <span class="photos-counter-status is-ok">(OK - Limite por upload: ${maxPhotosPerUpload})</span>`;
        $counter.addClass('is-ok');
      }
      $counter.html(message);
    } else {
      $counter.html('Nenhuma foto selecionada para upload');
      $counter.addClass('is-empty');
    }
  }

  function switch_disable_text(disable){
    let $submit = $('.send-files');
    let $dis_txt = $submit.val();
    $submit.val($submit.data('disable-with')).data('disable-with', $dis_txt).prop('disabled', disable);
  }

  function handleFail(context, errors){
    let $msg = context.find('.status');
    $msg.html(null);
    for(let idx in errors){
       $msg.append('<span class="label label-important">'+errors[idx]+'</span>&nbsp;');
    }
  }
  $('form.new_album_photo').submit(function(){
    let $this = $(this);
    let $items = $this.find('.repo-item');
    if($items.length == 0){
      return false;
    }
    uploadQueue = [];
    $items.each(function(){
      let $item = $(this);
      $item.find('.status').html('<img src="'+assetPath('loading-bar.gif')+'"/>').addClass('loading');
      uploadQueue.push($item);
    });
    switch_disable_text(true);
    FlashMsg.clear();
    processUploadQueue();
    return false;
  });

  $('form.new_album_photo').fileupload({
    paramName: 'album_photo[image]',
    dataType: 'json',
    url: $('form.new_album_photo').prop('action') + '.json',
    add: function (e, data) {
      let $repoItem = $('.repo-template').clone(true);
      $repoItem.removeClass('repo-template').addClass('repo-item').show();
      $repoItem.find('#album_photo_image').val(data.files[0].name);
      $repoItem.find('.file-name').text(data.files[0].name);

      if ((/image/i).test(data.files[0].type)) {
        let img = document.createElement('img');
        if (typeof URL !== 'undefined' && URL.createObjectURL) {
          let objectUrl = URL.createObjectURL(data.files[0]);
          $repoItem.data('previewObjectUrl', objectUrl);
          img.onload = function() {
            revokePreviewUrl($repoItem);
          };
          img.onerror = function() {
            revokePreviewUrl($repoItem);
          };
          img.src = objectUrl;
        } else if (typeof FileReader !== 'undefined') {
          let reader = new FileReader();
          reader.onload = function(evt){
            img.src = evt.target.result;
          };
          reader.readAsDataURL(data.files[0]);
        }
        $(img).addClass('preview');
        $repoItem.find('#album_photo_image').hide().after(img);
      } else {
        console.warn('Selected file is not an image');
      }
      $repoItem.appendTo($('#upload-preview'));
      $repoItem.data('dataobj', data);

      data.context = $repoItem;
      check_uploads();
    },
    always: function (e, data) {
      finishAlbumUploadItem(data.context);
    },
    done: function (e, data) {
       ///No IE, mesmo com erro, ele dispara a função done, vindo do iframe
        handleAlbumUploadDone(data.context, data.result);
     },

     fail: function(e, data) {
        let errors = ['Erro ao enviar a foto. Tente novamente.'];
        try{
          if (data.jqXHR && data.jqXHR.responseText) {
            let response = JSON.parse(data.jqXHR.responseText);
            errors = response.errors || errors;
          }
        }catch(err){
          console.log('Error parsing response:', err);
          if (data.jqXHR && data.jqXHR.responseText) {
            errors = [data.jqXHR.responseText.split(/\r?\n/)[0] || 'Erro desconhecido ao enviar a foto.'];
          }
        }
        handleFail(data.context, errors);
     }
  });

  $('.trigger-form').click(function(){
    $('#current-photos .save-btn:not(.hide)').each(function(){
      $(this).find('[type=submit]').click();
    });
    const markedForDeletion = $('#current-photos .album-photo.marked-for-deletion');
    if (markedForDeletion.length > 0) {
      let processedCount = 0;
      const totalCount = markedForDeletion.length;

      markedForDeletion.each(function() {
        const $photo = $(this);
        const $deleteBtn = $photo.find('.close');

        if ($deleteBtn.length > 0) {
          $deleteBtn.attr('data-remote', 'true');
          $deleteBtn.attr('data-method', 'delete');
          const photoId = $photo.find('form').attr('id').replace('edit_album_photo_', '');
          $deleteBtn.attr('href', `/admin/albums/${window.location.pathname.split('/')[3]}/album_photos/${photoId}`);
          $photo.one('ajax:success', function(e, data, status, xhr) {
            processedCount++;
            $photo.fadeOut(function() {
              $(this).remove();
            });

            if (processedCount >= totalCount) {
              $('form.edit_album').submit();
            }
          });
          $photo.one('ajax:error', function() {
            processedCount++;

            if (processedCount >= totalCount) {
              $('form.edit_album').submit();
            }
          });
          $deleteBtn.trigger('click');
        } else {
          processedCount++;
          if (processedCount >= totalCount) {
            $('form.edit_album').submit();
          }
        }
      });
    } else {
      $('form.edit_album').submit();
    }

    return false;
  });

  $('.form-actions .btn-default').click(function(e) {
    const recentUploads = $('.uploaded-in-session');
    const markedForDeletion = $('#current-photos .album-photo.marked-for-deletion');

    if (recentUploads.length > 0 || markedForDeletion.length > 0) {
      e.preventDefault();

      let message = '';
      if (recentUploads.length > 0 && markedForDeletion.length > 0) {
        message = `Você tem ${recentUploads.length} foto(s) enviada(s) nesta sessão e ${markedForDeletion.length} foto(s) marcada(s) para exclusão. Deseja cancelar e remover essas mudanças?`;
      } else if (recentUploads.length > 0) {
        message = `Você tem ${recentUploads.length} foto(s) enviada(s) nesta sessão. Deseja cancelar e remover essas fotos?`;
      } else {
        message = `Você tem ${markedForDeletion.length} foto(s) marcada(s) para exclusão. Deseja cancelar e manter essas fotos?`;
      }

      if (confirm(message)) {
        markedForDeletion.each(function() {
          $(this).removeClass('marked-for-deletion');
          $(this).find('.deletion-overlay').remove();
        });
        let processedCount = 0;
        const totalCount = recentUploads.length;
        const redirectUrl = $(this).attr('href');

        if (totalCount === 0) {
          globalThis.location.href = redirectUrl;
          return;
        }

        recentUploads.each(function() {
          const $photo = $(this);
          const $deleteBtn = $photo.find('.close');

          if ($deleteBtn.length > 0) {
            $deleteBtn.attr('data-remote', 'true');
            $deleteBtn.attr('data-method', 'delete');
            const photoId = $photo.find('form').attr('id').replace('edit_album_photo_', '');
            $deleteBtn.attr('href', `/admin/albums/${window.location.pathname.split('/')[3]}/album_photos/${photoId}`);
            $photo.one('ajax:success', function() {
              processedCount++;
              console.log(`Recent upload removed: ${processedCount}/${totalCount}`);

              if (processedCount >= totalCount) {
                console.log('All changes cancelled, redirecting...');
                setTimeout(function() {
                  globalThis.location.href = redirectUrl;
                }, 500);
              }
            });
            $photo.one('ajax:error', function() {
              processedCount++;
              console.log(`Recent upload removal failed: ${processedCount}/${totalCount}`);

              if (processedCount >= totalCount) {
                console.log('Processing finished (with errors), redirecting...');
                setTimeout(function() {
                  globalThis.location.href = redirectUrl;
                }, 500);
              }
            });
            $deleteBtn.trigger('click');
          } else {
            processedCount++;
            if (processedCount >= totalCount) {
              globalThis.location.href = redirectUrl;
            }
          }
        });
      }
    }
  });

  const input = document.querySelector('#album_photo_image');
  if (input) {
    console.log('File input found, attaching listener');
    input.addEventListener('change', (e) => {
        console.log('=== FILE INPUT CHANGE EVENT ===');
        console.log('Files selected:', e.target.files.length);
        for(let i = 0; i < e.target.files.length; i++) {
          console.log(`File ${i+1}:`, e.target.files[i].name, e.target.files[i].type);
        }
    });
  } else {
    console.error('File input #album_photo_image not found!');
  }

  $("input[type='submit']").click(function(){
    return check_uploads_and_submit();
  });

  function check_uploads_and_submit() {
    const previewCount = $('#upload-preview .repo-item:not(.repo-template):visible').length;
    const maxPhotosPerUpload = 100;

    console.log('=== CHECK_UPLOADS_AND_SUBMIT ===');
    console.log('Preview count for submit:', previewCount);
    console.log('Max per upload:', maxPhotosPerUpload);

    if (previewCount > maxPhotosPerUpload) {
      FlashMsg.error([`É possível fazer o upload de até ${maxPhotosPerUpload} fotos por vez. Você selecionou ${previewCount} foto(s). Por favor, remova ${previewCount - maxPhotosPerUpload} foto(s).`], '#tab-photos');
      return false;
    }
    return true;
  }

  // =======================================================================
  // Drag & Drop reordering + Quick Sort Buttons (Name, Size, Date, Reset)
  // =======================================================================
  const $grid = $('#current-photos');
  const sortUrl = $grid.data('sort-url');
  const canSort = String($grid.data('can-sort')) === 'true' && !!sortUrl;
  const $sortStatus = $('#album-sort-status');
  const sortDirections = { name: 1, size: -1, created: -1 };

  function setSortStatus(text, isError) {
    if (!$sortStatus.length) return;
    $sortStatus.text(text).toggleClass('is-error', !!isError);
  }

  function persistPhotoOrder() {
    if (!canSort) return;
    const photoIds = [];
    $grid.find('.album-photo-tile').each(function () {
      const id = $(this).data('photo-id') || $(this).find('.album-photo').data('photo-id');
      if (id) photoIds.push(id);
    });
    if (!photoIds.length) return;

    setSortStatus('Salvando ordem...');
    $.ajax({
      url: sortUrl,
      method: 'POST',
      dataType: 'json',
      data: { photo_ids: photoIds }
    }).done(function () {
      setSortStatus('Ordem salva');
    }).fail(function () {
      setSortStatus('Erro ao salvar ordem', true);
    });
  }

  if (canSort) {
    let draggedTile = null;

    $grid.on('dragstart', '.album-photo-tile', function (e) {
      if ($(e.target).is('input, textarea, button, a')) {
        e.preventDefault();
        return;
      }
      draggedTile = this;
      $(this).addClass('is-dragging');
      if (e.originalEvent && e.originalEvent.dataTransfer) {
        e.originalEvent.dataTransfer.effectAllowed = 'move';
        try {
          e.originalEvent.dataTransfer.setData('text/plain', String($(this).data('photo-id') || ''));
        } catch (_err) {}
      }
    });

    $grid.on('dragover', '.album-photo-tile', function (e) {
      if (!draggedTile || draggedTile === this) return;
      e.preventDefault();
      if (e.originalEvent && e.originalEvent.dataTransfer) {
        e.originalEvent.dataTransfer.dropEffect = 'move';
      }
      $(this).addClass('is-drag-target');
    });

    $grid.on('dragleave', '.album-photo-tile', function () {
      $(this).removeClass('is-drag-target');
    });

    $grid.on('drop', '.album-photo-tile', function (e) {
      if (!draggedTile || draggedTile === this) return;
      e.preventDefault();
      const target = this;
      $(target).removeClass('is-drag-target');

      const tiles = $grid.children('.album-photo-tile').toArray();
      const fromIdx = tiles.indexOf(draggedTile);
      const toIdx = tiles.indexOf(target);
      if (fromIdx < toIdx) {
        $(target).after(draggedTile);
      } else {
        $(target).before(draggedTile);
      }
      persistPhotoOrder();
    });

    $grid.on('dragend', '.album-photo-tile', function () {
      $(this).removeClass('is-dragging');
      $grid.find('.album-photo-tile').removeClass('is-drag-target');
      draggedTile = null;
    });

    $('[data-album-sort]').on('click', function () {
      const mode = $(this).data('album-sort');
      const tiles = $grid.children('.album-photo-tile').toArray();
      if (tiles.length < 2) return;

      $('[data-album-sort]').removeClass('active');
      if (mode !== 'reset') $(this).addClass('active');

      const dir = mode === 'reset' ? 1 : (sortDirections[mode] || 1);
      if (mode !== 'reset') sortDirections[mode] = -dir;

      tiles.sort(function (a, b) {
        const $a = $(a);
        const $b = $(b);
        if (mode === 'name') {
          const na = String($a.data('photo-name') || $a.find('.album-photo').data('photo-name') || '');
          const nb = String($b.data('photo-name') || $b.find('.album-photo').data('photo-name') || '');
          return na.localeCompare(nb, 'pt-BR') * dir;
        }
        if (mode === 'size') {
          const sa = Number($a.data('photo-size') || $a.find('.album-photo').data('photo-size') || 0);
          const sb = Number($b.data('photo-size') || $b.find('.album-photo').data('photo-size') || 0);
          return (sa - sb) * dir;
        }
        if (mode === 'created') {
          const ca = Number($a.data('photo-created') || $a.find('.album-photo').data('photo-created') || 0);
          const cb = Number($b.data('photo-created') || $b.find('.album-photo').data('photo-created') || 0);
          return (ca - cb) * dir;
        }
        // reset -> original creation order (id ASC)
        const oa = Number($a.data('photo-original-order') || $a.data('photo-id') || 0);
        const ob = Number($b.data('photo-original-order') || $b.data('photo-id') || 0);
        return oa - ob;
      });

      $grid.append(tiles);
      persistPhotoOrder();
    });
  }
});
