//= require tinymce

(function(window, $) {
  function configureBaseUrl() {
    if (window.tinymce) {
      window.tinymce.baseURL = '/assets/tinymce';
    }
  }

  function fileSelection(id) {
    return function(sel) {
      if (sel) {
        $('#' + id).val(sel[0].original_path.replace(/\?\d+$/, ''));

        if (window.tinyMCE && window.tinyMCE.activeEditor && window.tinyMCE.activeEditor.windowManager.windows[0]) {
          window.tinyMCE.activeEditor.windowManager.windows[0].find('#alt').value(sel[0].description);
        }

        var fieldElm = $('#' + id)[0];
        if (!fieldElm) return;
        if ("createEvent" in document) {
          var evt = document.createEvent("HTMLEvents");
          evt.initEvent("change", false, true);
          fieldElm.dispatchEvent(evt);
        } else {
          fieldElm.fireEvent("onchange");
        }
      }
    };
  }

  function fileBrowserCallback(id, value, ftype) {
    var WEBY = window.WEBY || {};
    if (ftype == 'image') {
      if (WEBY.getRepositoryDialog) {
        WEBY.getRepositoryDialog().open({
          file_types: ["image"],
          selected: value,
          multiple: false,
          include_others: true,
          onsubmit: fileSelection(id)
        });
      }
    } else if (ftype == 'file') {
      if (WEBY.getTargetDialog) {
        WEBY.getTargetDialog().open({
          editable_url: true,
          onsubmit: function(sel, url) {
            $('#' + id).val(url);
          }
        });
      }
    } else if (ftype == 'media') {
      if (WEBY.getRepositoryDialog) {
        WEBY.getRepositoryDialog().open({
          file_types: ["video", "audio"],
          selected: value,
          multiple: false,
          onsubmit: fileSelection(id)
        });
      }
    }
  }

  function editorSetup(ed) {
    ed.on('NodeChange', function(e) {
      if (e && e.element.nodeName.toLowerCase() == 'img') {
        var width = e.element.width, height = e.element.height;
      }
    });
  }

  function getEditorLanguage() {
    var lang = $("html").attr("lang") || "pt-BR";
    return lang.replace('-', '_');
  }

  function buildAdvanceConfig(extra) {
    return $.extend({
      plugins: [
        "advlist autolink link image lists charmap preview hr anchor template",
        "searchreplace wordcount visualblocks visualchars code codesample fullscreen insertdatetime media",
        "table contextmenu directionality paste textcolor"
      ],
      toolbar1: "undo redo | bold italic underline strikethrough | alignleft aligncenter alignright alignjustify | styleselect | fontsizeselect",
      toolbar2: "forecolor backcolor | bullist numlist outdent indent | link unlink anchor image media template | removeformat | code codesample preview fullscreen",
      language: getEditorLanguage(),
      extended_valid_elements: "div[*],span[*],iframe[src|width|height|name|align|frameborder|scrolling|id|onload|allowfullscreen],applet[code|codebase|archive|name|id|width|height|param],video[*],source[*],audio[*]",
      paste_word_valid_elements: "@[style,class],-strong/b,-em/i,-span,-p,-ol,-ul,-li,-table,-tr[*],-td[colspan|rowspan],-th[*],-thead,-tfoot,-tbody,-a[href|name],sub,sup,strike,br,u",
      paste_retain_style_properties: 'all',
      menubar: "edit format insert table view",
      style_formats: [
        {title: 'Outros', items: [
          {title: 'Address', format: 'address'}
        ]}
      ],
      content_css: '/assets/weby-assets.css',
      templates: [
        {title: 'Card Equipe Horizontal', url: '/admin/pages/template/card_team_horizontal.html'},
        {title: 'Card Equipe Vertical', url: '/admin/pages/template/card_team_vertical_01.html'},
        {title: '2 Cards Equipe Vertical', url: '/admin/pages/template/card_team_vertical_02.html'},
        {title: '3 Cards Equipe Vertical', url: '/admin/pages/template/card_team_vertical_03.html'}
      ],
      style_formats_merge: true,
      browser_spellcheck: true,
      fontsize_formats: "8pt 10pt 12pt 14pt 18pt 24pt 36pt",
      image_advtab: true,
      image_caption: true,
      relative_urls: false,
      entity_encoding: 'raw',
      toolbar_items_size: 'small',
      file_browser_callback: fileBrowserCallback,
      setup: editorSetup,
      resize: "both"
    }, extra);
  }

  function buildSimpleConfig(extra) {
    return $.extend({
      plugins: [
        "advlist autolink link image lists charmap preview hr anchor",
        "searchreplace wordcount visualblocks visualchars code fullscreen insertdatetime media",
        "table contextmenu directionality paste textcolor"
      ],
      menubar: "edit format insert table view",
      style_formats: [
        {title: 'Outros', items: [
          {title: 'Address', format: 'address'}
        ]}
      ],
      style_formats_merge: true,
      browser_spellcheck: true,
      relative_urls: false,
      entity_encoding: 'raw',
      toolbar_items_size: 'small',
      file_browser_callback: fileBrowserCallback,
      toolbar: "undo redo | bold italic underline strikethrough | forecolor backcolor | alignleft aligncenter alignright alignjustify | bullist numlist | link unlink image | removeformat | code preview fullscreen",
      language: getEditorLanguage(),
      extended_valid_elements: "div[*],span[*],iframe[src|width|height|name|align|frameborder|scrolling|id|onload|allowfullscreen],applet[code|codebase|archive|name|id|width|height|param],video[*],source[*],audio[*]",
      setup: editorSetup,
      resize: "both"
    }, extra);
  }

  function initTargets($root, selector, configBuilder) {
    if (!window.tinymce) return;
    $root.find(selector).each(function() {
      var el = this;
      if (el.id && window.tinymce.get(el.id)) return;
      window.tinymce.init(configBuilder({ target: el }));
    });
  }

  window.webyInitTinymce = function(container) {
    if (!window.tinymce) return;
    configureBaseUrl();
    var $root = container ? $(container) : $(document);
    initTargets($root, 'textarea.mceAdvance', buildAdvanceConfig);
    initTargets($root, 'textarea.mceSimple', buildSimpleConfig);
  };

  window.webyDestroyTinymce = function(container) {
    if (!window.tinymce || !window.tinymce.editors) return;
    var rootEl = container ? $(container)[0] : null;
    window.tinymce.editors.slice().forEach(function(editor) {
      var el = editor.getElement && editor.getElement();
      if (!rootEl || (el && rootEl.contains(el))) {
        editor.remove();
      }
    });
  };

  window.webySyncTinymce = function(container) {
    if (!window.tinymce || !window.tinymce.editors) return;
    var rootEl = container ? $(container)[0] : null;
    window.tinymce.editors.forEach(function(editor) {
      var el = editor.getElement && editor.getElement();
      if (!rootEl || (el && rootEl.contains(el))) {
        editor.save();
      }
    });
  };

  $(document).ready(function() {
    window.webyInitTinymce(document);
  });
})(window, jQuery);
