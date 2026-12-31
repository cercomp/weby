$(document).ready(function(){
  $('.setting-input input[type="checkbox"]').change(function(){
    var $input = $(this).parents('.setting-input').find('.setting-field');
    $input.prop('disabled', !$(this).is(":checked"));
    var aux = $input.val();
    $input.val($input.data('disabledtext'));
    $input.data('disabledtext', aux);
  });

  $('.select2').select2({
    width: 'resolve'
  });

  // Live filter across all setting groups
  var $search = $('#settings-search');
  var $status = $('#settings-search-status');
  var $empty = $('#settings-empty-state');
  var $tabbable = $('.settings-tabbable');

  if ($search.length) {
    $search.on('input', function() {
      var query = $.trim($(this).val()).toLowerCase();
      var totalMatches = 0;

      if (!query) {
        $tabbable.removeClass('is-filtering');
        $('.setting-row').show();
        $('.settings-tab-content > .tab-pane').show();
        $('.settings-group-tabs li').show();
        $empty.attr('hidden', 'hidden');
        $status.text('');
        return;
      }

      $tabbable.addClass('is-filtering');

      $('.settings-tab-content > .tab-pane').each(function() {
        var $pane = $(this);
        var paneMatches = 0;
        $pane.find('.setting-row').each(function() {
          var $row = $(this);
          var haystack = String($row.data('search') || '');
          var match = haystack.indexOf(query) !== -1;
          $row.toggle(match);
          if (match) {
            paneMatches++;
            totalMatches++;
          }
        });
        $pane.toggle(paneMatches > 0);
      });

      $empty.prop('hidden', totalMatches > 0);
      $status.text(
        totalMatches === 1
          ? '1 configuração encontrada'
          : totalMatches + ' configurações encontradas'
      );
    });
  }
});