$(document).ready(function(){
  var $dirtyStatus = $('#roles-dirty-status');
  var $resetBtn = $('#roles-reset-btn');

  // Snapshot initial state so bulk select/unselect and undo always stay accurate
  $('.right-checkbox [type=checkbox]').each(function() {
    var $cb = $(this);
    if (!$cb.data('original')) {
      $cb.data('original', $cb.is(':checked') ? 'on' : 'off');
    }
  });

  function updateDirtyStatus() {
    var count = $('.right-checkbox [type=checkbox].dirty').length;
    if ($resetBtn.length) {
      $resetBtn.prop('disabled', count === 0);
    }
    if ($dirtyStatus.length) {
      if (count === 0) {
        $dirtyStatus.text('').removeClass('has-changes');
      } else {
        $dirtyStatus
          .text(count === 1 ? '1 alteração não salva' : count + ' alterações não salvas')
          .addClass('has-changes');
      }
    }
  }

  function syncDirty($cb) {
    var origState = $cb.data('original') === 'on';
    $cb.toggleClass('dirty', $cb.is(':checked') !== origState);
  }

  $('.right-checkbox [type=checkbox]').change(function(){
    syncDirty($(this));
    updateDirtyStatus();
  });

  var revertToOriginal = function(selector) {
    $(selector).each(function(){
      var $cb = $(this);
      var origState = $cb.data('original') === 'on';
      $cb.removeClass('dirty').prop('checked', origState);
    });
    updateDirtyStatus();
    return false;
  };

  $('.reset-all').click(function(){
    return revertToOriginal('.dirty[type=checkbox]');
  });
  $('.reset-role').click(function(){
    return revertToOriginal('.dirty[type=checkbox][data-role=' + $(this).data('role') + ']');
  });
  $('.reset-group').click(function(){
    return revertToOriginal('.dirty[type=checkbox][data-group=' + $(this).data('group') + ']');
  });
  $('.reset-group-role').click(function(){
    return revertToOriginal('.dirty[type=checkbox][data-group=' + $(this).data('group') + '][data-role=' + $(this).data('role') + ']');
  });

  var setChecked = function(selector, status) {
    $(selector).each(function() {
      var $cb = $(this);
      $cb.prop('checked', status);
      syncDirty($cb);
    });
    updateDirtyStatus();
    return false;
  };

  $('.check-all-role').click(function(){
    return setChecked('[data-role=' + $(this).data('role') + ']', $(this).data('chkd'));
  });

  $('.check-group-rights').click(function(){
    return setChecked('[data-group=' + $(this).data('group') + ']', $(this).data('chkd'));
  });

  $('.check-group-role').click(function(){
    return setChecked('[data-group=' + $(this).data('group') + '][data-role=' + $(this).data('role') + ']', $(this).data('chkd'));
  });

  $('.check-right-roles').click(function(){
    return setChecked('[data-group=' + $(this).data('group') + '][data-right=' + $(this).data('right') + ']', $(this).data('chkd'));
  });

  // Live filter across permission groups and rows
  var $search = $('#roles-search');
  var $empty = $('#roles-empty-state');

  if ($search.length) {
    $search.on('input', function() {
      var query = $.trim($(this).val()).toLowerCase();
      if (!query) {
        $('.roles-group-card').show();
        $('.roles-perm-row').show();
        $empty.attr('hidden', 'hidden');
        return;
      }

      var visibleGroups = 0;
      $('.roles-group-card').each(function() {
        var $group = $(this);
        var groupText = String($group.data('group-search') || '');
        var groupMatch = groupText.indexOf(query) !== -1;
        var rowMatches = 0;

        $group.find('.roles-perm-row').each(function() {
          var $row = $(this);
          var rowText = String($row.data('perm-search') || '');
          var match = groupMatch || rowText.indexOf(query) !== -1;
          $row.toggle(match);
          if (match) rowMatches++;
        });

        var showGroup = rowMatches > 0;
        $group.toggle(showGroup);
        if (showGroup) visibleGroups++;
      });

      $empty.prop('hidden', visibleGroups > 0);
    });
  }

  updateDirtyStatus();
});
