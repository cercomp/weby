//= require jquery
//= require jquery_ujs
//= require bootstrap
//= require tables
//= require_self

var WEBY = {};

var assetPath = function(file_path) {
  var storage = $('meta[name=storage]');
  if (storage.length > 0) {
    return "//"+storage.attr('content')+"/assets/"+file_path;
  }
  return "/assets/"+file_path;
}

$(document).ready(function() {
  // Animated Weby logo Ajax indicator (centered overlay)
  var webyLoaderMarkup = [
    '<div id="loading-modal" class="weby-loader-overlay hide" role="status" aria-live="polite" aria-label="Carregando">',
      '<div class="weby-loader-card">',
        '<svg class="weby-logo-loader" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160" width="64" height="64" fill="none" aria-hidden="true">',
          '<g class="weby-loader-orbit">',
            '<line class="weby-loader-spoke" x1="80.0" y1="59.0" x2="80.0" y2="29.0" stroke-width="4.8" stroke-linecap="round"/>',
            '<line class="weby-loader-spoke" x1="98.2" y1="69.5" x2="124.2" y2="54.5" stroke-width="4.8" stroke-linecap="round"/>',
            '<line class="weby-loader-spoke" x1="98.2" y1="90.5" x2="124.2" y2="105.5" stroke-width="4.8" stroke-linecap="round"/>',
            '<line class="weby-loader-spoke" x1="80.0" y1="101.0" x2="80.0" y2="131.0" stroke-width="4.8" stroke-linecap="round"/>',
            '<line class="weby-loader-spoke" x1="61.8" y1="90.5" x2="35.8" y2="105.5" stroke-width="4.8" stroke-linecap="round"/>',
            '<line class="weby-loader-spoke" x1="61.8" y1="69.5" x2="35.8" y2="54.5" stroke-width="4.8" stroke-linecap="round"/>',
            '<polygon class="weby-loader-node weby-loader-node-primary n1" points="80.0,7.5 98.6,18.2 98.6,39.8 80.0,50.5 61.4,39.8 61.4,18.2"/>',
            '<polygon class="weby-loader-node weby-loader-node-secondary n2" points="124.2,40.5 136.3,47.5 136.3,61.5 124.2,68.5 112.0,61.5 112.0,47.5"/>',
            '<polygon class="weby-loader-node weby-loader-node-primary n3" points="124.2,84.0 142.8,94.8 142.8,116.2 124.2,127.0 105.5,116.2 105.5,94.8"/>',
            '<polygon class="weby-loader-node weby-loader-node-secondary n4" points="80.0,117.0 92.1,124.0 92.1,138.0 80.0,145.0 67.9,138.0 67.9,124.0"/>',
            '<polygon class="weby-loader-node weby-loader-node-primary n5" points="35.8,84.0 54.5,94.8 54.5,116.2 35.8,127.0 17.2,116.2 17.2,94.8"/>',
            '<polygon class="weby-loader-node weby-loader-node-secondary n6" points="35.8,40.5 48.0,47.5 48.0,61.5 35.8,68.5 23.7,61.5 23.7,47.5"/>',
          '</g>',
          '<circle class="weby-loader-core" cx="80" cy="80" r="21" fill="none" stroke-width="4.8"/>',
        '</svg>',
        '<span class="weby-loader-label">Carregando…</span>',
      '</div>',
    '</div>'
  ].join('');
  $('body').append($(webyLoaderMarkup));
  $(document).ajaxSend(function(ev, jqXHR, options){
    if(options.files){
      return;
    }
    var panel = $('#loading-modal');
    //Do not use the .modal() function. If there is another modal it generates anomalous behaviour
    panel.removeClass('hide');
  }).ajaxComplete(function(evt,xhr){
    $('#loading-modal').addClass('hide');
    FlashMsg.notify(xhr.status);
  });

  $(document).on('change', '.pagination select', function(){
   //window.location = $(this).find('option:selected').data('url');
   $.getScript($(this).find('option:selected').data('url'));
  });

  $(window).scroll(function(){
     var w=$(this);
     var pos = w.scrollTop()/($(document).height()-w.height());
     if(pos > .8){
       loadMoreSites();
     }
  });

  $('.switch').click(function(){
     var swi = $(this);
     $('.switch-panel').toggle('fast');
     var text = swi.data('switchtext') || swi.text();
     swi.data('switchtext', swi.text());
     swi.text(text);
  });

  var hash = location.hash
    , hashPieces = ((hash.split('?')[0] == "") ? 0 : hash.split('?'))
    , activeTab = $('[href=' + hashPieces[0] + ']');
  activeTab && activeTab.tab('show');
});

function loadMoreSites(){
  if($('.next-load')[0]){
    loader = $('.next-load').remove();
    $.get(loader.data('url'), function(data){
      if($(data).is('#sites')){
        $('#sites').append($(data).html());
      }
    });
  }
  return false;
}

function loadMoreNotifications(){
   if($('.next-load-notifications')[0]){
       loader = $('.next-load-notifications');
       $.get(loader.data('url'), function(data){
           $('.load-more').html(null);
           $(data).each(function(){
              if($(this).is('table')){
                $('table.notifications').append($(this).find('tbody > tr'));
              }else if($(this).is('.load-more')){
                $('.load-more').html(this);
              }
           });
       });
   }
   return false;
}
