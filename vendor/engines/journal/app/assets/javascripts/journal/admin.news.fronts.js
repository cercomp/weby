$(document).ready(function() {
  var frontsXhr = null;

  var checkFrontsBulk = function() {
    var $fronts = $('#fronts');
    var $checked = $fronts.find('[name=select_item]:checked');
    if ($checked.length > 0) {
      $fronts.find('.bulk-actions').animate({ height: 62 }, 200);
    } else {
      $fronts.find('.bulk-actions').animate({ height: 0 }, 200);
    }
    var $destroyMany = $fronts.find('.destroy-many');
    if ($destroyMany.length) {
      var baseHref = $destroyMany.attr('href').split('?')[0];
      var ids = $checked.map(function() { return $(this).val(); }).get().join(',');
      $destroyMany.attr('href', baseHref + '?ids=' + ids);
    }
  };

  window.initFrontsList = function() {
    var $list = $('#list');
    if ($list.length > 0) {
      if ($list.data('uiSortable')) {
        $list.sortable('destroy');
      }
      $list.sortable({
        axis: 'y',
        dropOnEmpty: false,
        handle: '.handle',
        items: 'tbody > tr',
        opacity: 0.7,
        scroll: true,
        forcePlaceholderSize: true,
        placeholder: 'drop-here',
        tolerance: 'pointer',
        start: function(event, ui) {
          ui.placeholder.html('<td colspan="' + ui.helper.find('td').length + '">&nbsp;</td>');
        },
        update: function(ev, ui) {
          var id_moved = ui.item.attr('id').replace('sort_news_', '');
          var id_after = ui.item.next().attr('id') ? ui.item.next().attr('id').replace('sort_news_', '') : 0;
          var id_before = ui.item.prev().attr('id') ? ui.item.prev().attr('id').replace('sort_news_', '') : 0;
          $.ajax({
            type: 'post',
            data: { 'id_moved': id_moved, 'id_after': id_after, 'id_before': id_before },
            dataType: 'script',
            complete: function() { ui.item.effect('pulsate', { times: 1 }, 350); },
            error: function() { $list.sortable('cancel'); },
            url: $list.data('sort-url')
          });
        }
      });
    }
    checkFrontsBulk();
  };

  window.initFrontsList();

  $('#fronts').on('change', '[name=select_all]', function() {
    $('#fronts').find('[name=select_item]').prop('checked', $(this).is(':checked'));
    checkFrontsBulk();
  });

  $('#fronts').on('change', '[name=select_item]', checkFrontsBulk);

  $('#fronts').on('click', '.pagination a[data-remote="true"]', function() {
    var href = $(this).attr('href');
    if (href && window.history && window.history.replaceState) {
      window.history.replaceState({}, '', href);
    }
  });

  var $categoryFilter = $('#filter-category');
  $categoryFilter.select2({
    placeholder: $categoryFilter.data('placeholder') || "Filtrar por categoria",
    width: 'resolve'
  });

  var submitFrontsFilter = function() {
    var $form = $('#fronts-filter-form');
    if (!$form.length) return;

    var query = $form.serialize();
    var actionUrl = $form.attr('action');
    var fullUrl = query ? (actionUrl + '?' + query) : actionUrl;

    if (window.history && window.history.replaceState) {
      window.history.replaceState({}, '', fullUrl);
    }

    if (frontsXhr && frontsXhr.readyState !== 4) {
      frontsXhr.abort();
    }

    frontsXhr = $.ajax({
      url: actionUrl,
      type: 'GET',
      data: query,
      dataType: 'script'
    });
  };

  $categoryFilter.on('change', submitFrontsFilter);

  $('#fronts-filter-form').on('submit', function(ev) {
    ev.preventDefault();
    submitFrontsFilter();
  });
});
