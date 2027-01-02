//= require jquery-ui/widget
//= require fileupload/jquery.iframe-transport
//= require fileupload/jquery.fileupload
//= require_self
$(function () {
    var MAX_CONCURRENT_UPLOADS = 4;
    var uploadQueue = [];
    var activeUploads = 0;
    var directUploader = (typeof window.WebyUploader === 'function')
      ? new window.WebyUploader({ scope: 'repository', maxConcurrent: MAX_CONCURRENT_UPLOADS })
      : null;

    function revokePreviewUrl($container) {
      var objectUrl = $container && $container.data('previewObjectUrl');
      if (objectUrl && typeof URL !== 'undefined' && URL.revokeObjectURL) {
        URL.revokeObjectURL(objectUrl);
        $container.removeData('previewObjectUrl');
      }
    }

    ///Retirar o div invisivel de template para fora da tag form
    $('.repo-template').insertAfter($('#create-repository-form'));

    ////Evento do click do botão de excluir o arquivo
    $('#upload-preview').on('click', '.close', function(){
      var $item = $(this).parents('.closeable');
      revokePreviewUrl($item);
      $item.fadeOut(function(){
        $(this).remove();
      });
    });

    function switch_disable_text(disable){
      var $submit = $('.send-files');
      var $dis_txt = $submit.val();
      $submit.val($submit.data('disable-with')).data('disable-with', $dis_txt).prop('disabled', disable);
    }

    function handleFail(context, errors){
      var $msg = context.find('.status');
      $msg.html(null);
      for(var idx in errors){
         $msg.append('<span class="label label-important">'+errors[idx]+'</span>&nbsp;');
      }
    }

    function handleSuccess($repoItem, result) {
      $repoItem.find('.status').html('<span class="label label-success">'+result.message+'</span>&nbsp;<a href="'+result.url+'"><span class="glyphicon glyphicon-eye-open"></span></a>');
      $repoItem.removeClass('repo-item');
      $repoItem.find('#repository_description').prop('disabled', true);
      if (result.repository && result.repository.archive_url) {
        $repoItem.find('img.preview').wrap($('<a href="'+result.repository.archive_url+'" target="_blank"></a>'));
      }
    }

    function finishItem($item) {
      $item.find('.status').removeClass('loading');
      revokePreviewUrl($item);
      activeUploads = Math.max(0, activeUploads - 1);
      processUploadQueue();
    }

    function buildFormPayload($item) {
      return {
        "repository[site_id]": $('#repository_site_id').val(),
        "repository[description]": $item.find('#repository_description').val(),
        "repository[title]": $item.find('#repository_title').val(),
        "repository[legend]": $item.find('#repository_legend').val()
      };
    }

    function processUploadQueue() {
      while (activeUploads < MAX_CONCURRENT_UPLOADS && uploadQueue.length > 0) {
        var $item = uploadQueue.shift();
        if (!$item || !document.body.contains($item[0])) {
          continue;
        }
        var dataObj = $item.data('dataobj');
        if (!dataObj) {
          continue;
        }
        activeUploads++;
        sendItem($item, dataObj);
      }
      if (activeUploads === 0 && uploadQueue.length === 0 && $('.status.loading').length === 0) {
        switch_disable_text(false);
      }
    }

    function sendItem($item, dataObj) {
      var file = dataObj.files && dataObj.files[0];
      var statusEl = $item.find('.status')[0];

      if (!directUploader || !file) {
        dataObj.formData = buildFormPayload($item);
        dataObj.submit();
        return;
      }

      directUploader.uploadFile(file, function (pct) {
        if (window.WebyUploader && window.WebyUploader.renderProgress) {
          window.WebyUploader.renderProgress(statusEl, pct);
        }
      }).then(function (result) {
        if (!result || result.mode === 'fallback_form') {
          dataObj.formData = buildFormPayload($item);
          dataObj.submit();
          return;
        }

        var actionUrl = $('#create-repository-form').prop('action') + '.json';
        return directUploader.postJson(
          actionUrl,
          {
            direct_upload_key: result.key,
            repository: {
              site_id: $('#repository_site_id').val(),
              description: $item.find('#repository_description').val(),
              title: $item.find('#repository_title').val(),
              legend: $item.find('#repository_legend').val()
            }
          },
          'Erro ao registrar arquivo no repositório.'
        ).then(function (data) {
          if (data && data.errors) {
            handleFail($item, data.errors);
          } else {
            handleSuccess($item, data);
          }
          finishItem($item);
        });
      }).catch(function (err) {
        handleFail($item, [(err && err.message) || 'Erro ao enviar arquivo.']);
        finishItem($item);
      });
    }

    ////Não envia o submit do form principal, e enfileira cada arquivo com concorrência limitada (FIFO 4x)
    $('#create-repository-form').submit(function(){
      var $items = $('.repo-item');
      if($items.length == 0){
        return false;
      }
      uploadQueue = [];
      $items.each(function(){
        var $item = $(this);
        $item.find('.status').html('<img src="'+assetPath('loading-bar.gif')+'"/>').addClass('loading');
        uploadQueue.push($item);
      });
      switch_disable_text(true);
      processUploadQueue();
      return false;
    });

    $('#create-repository-form').fileupload({
      paramName: 'repository[archive]',
      dataType: 'json',
      url: $('#create-repository-form').prop('action') + '.json',
      ////Evento de inclusão de arquivo, chamado para cada arquivo selecionado
      add: function (e, data) {

        ////Validação se o arquivo já foi incluído
        var included = false;
        $(".repo-item #repository_archive").each(function(){
          if($(this).val() == data.files[0].name){
            included = true;
          }
        });
        if(included){
          return;
        }

        var $repoItem = $('.repo-template').clone(true);

        $repoItem.removeClass('repo-template').addClass('repo-item').show();
        $repoItem.find('#repository_archive').val(data.files[0].name);
        /////Geração do thumbnail de preview via URL.createObjectURL (baixo consumo de RAM)
        if ((/image/i).test(data.files[0].type)) {
            var img = document.createElement('img');
            $(img).css({width: '80px'}).addClass('preview');
            var $div = $('<div/>');
            $div.css({width: '80px', height: '80px', overflow: 'hidden'});
            $div.html(img);

            if (typeof URL !== 'undefined' && URL.createObjectURL) {
                var objectUrl = URL.createObjectURL(data.files[0]);
                $repoItem.data('previewObjectUrl', objectUrl);
                img.onload = function(){
                  $repoItem.find('#repository_archive').hide().after($div);
                  revokePreviewUrl($repoItem);
                };
                img.onerror = function(){
                  revokePreviewUrl($repoItem);
                };
                img.src = objectUrl;
            } else if (typeof FileReader !== "undefined") {
                var reader = new FileReader();
                reader.onload = function(evt){
                    img.onload = function(){
                      $repoItem.find('#repository_archive').hide().after($div);
                    };
                    img.src = evt.target.result;
                };
                reader.readAsDataURL(data.files[0]);
            }
        }

        $repoItem.appendTo($('#upload-preview'));
        $repoItem.data('dataobj', data);

        data.context = $repoItem;
      },
      /////Evento de retorno do processamento (caminho fallback multipart)
      always: function (e, data) {
          finishItem(data.context);
      },
      done: function (e, data) {
         ///No IE, mesmo com erro, ele dispara a função done, vindo do iframe
          if(data.result.errors){
             handleFail(data.context, data.result.errors);
          }else{
            handleSuccess(data.context, data.result);
          }
       },

       fail: function(e, data) {
          try{
            var errors = JSON.parse(data.jqXHR.responseText).errors;
          }catch(err){
            var errors = [data.jqXHR.responseText.split(/\r?\n/)[0]];
          }
          handleFail(data.context, errors);
       }
    });
});
