module Weby
  class Assets
    def self.asset_host_for(source, request)
      if ENV['STORAGE_HOST'].present? || ENV['STORAGE_HOST_ASSETS'].present?
        upload_host = s3_host_for(ENV['STORAGE_HOST'], ENV['STORAGE_BUCKET'])
        album_host = if ENV['STORAGE_HOST_ALBUM'].present?
          s3_host_for(ENV['STORAGE_HOST_ALBUM'], ENV['STORAGE_BUCKET_ALBUM'])
        else
          upload_host
        end

        path = source.to_s
        return album_host if path.match?(%r{\A/up/\d+/albums/\d+})
        return upload_host if path.start_with?('/up/')
        return nil if ENV['ASSETS_LOCAL'].to_s == 'true'

        assets_host = ENV['STORAGE_HOST_ASSETS'].presence || ENV['STORAGE_HOST']
        assets_bucket = ENV['STORAGE_BUCKET_ASSETS'].presence || ENV['STORAGE_BUCKET']
        return nil if assets_host.blank? || assets_bucket.blank?

        s3_host_for(assets_host, assets_bucket)
      else
        return nil if !request

        settings = Weby::Settings::AssetHost
        return nil if settings.assets_host.blank? && settings.uploads_host.blank?
        return nil if request.ssl? && settings.disable_on_https
        return settings.assets_host if source.match(/^\/assets\//) && settings.assets_host.present?
        return settings.uploads_host if source.match(/^\/up\//) && settings.uploads_host.present?
      end
    end

    def self.s3_host_for(host, bucket)
      if host.to_s.include?('aws')
        "//#{bucket}.#{host}"
      else
        "//#{host}/#{bucket}"
      end
    end

    def self.find_asset path
      # this means compile=true (development)
      if Rails.application.assets
        Rails.application.assets.find_asset(path)
      else
        # in production look in the manifest
        Rails.application.assets_manifest.assets[path]
      end
    end

    class SkipMinifiedTerserCompressor
      VERSION = '1'

      def initialize(options = {})
        require 'terser'
        @compressor = ::Terser::Compressor.new(options)
        @cache_key = -"SkipMinifiedTerser:#{::Terser::VERSION}:#{VERSION}:#{@compressor.cache_key}"
      end

      def self.instance
        @instance ||= new
      end

      def self.call(input)
        instance.call(input)
      end

      def self.cache_key
        instance.cache_key
      end

      attr_reader :cache_key

      def call(input)
        name = input[:name].to_s
        filename = input[:filename].to_s
        return input[:data] if name.end_with?('.min') || filename.end_with?('.min.js')

        @compressor.call(input)
      end
    end

    def self.should_compile?(path)
      logical = path.to_s
      return false if logical.empty?
      return false if logical.match?(%r{(?:\A|/)_}) # Sass partials

      # Always keep binary/static assets (images, icons, fonts) except sourcemaps/archives
      return true if logical.match?(STATIC_EXTENSIONS)

      # TinyMCE loads plugins/skins/themes/langs dynamically from window.tinymce.baseURL = '/assets/tinymce'
      return true if logical.start_with?('tinymce/') && logical.end_with?('.js', '.css')

      # FullCalendar locale files loaded dynamically via I18n.locale
      return true if logical.match?(%r{\Afullcalendar/lang/[^/]+\.js\z})

      # Exact JS/CSS entrypoints used by app, themes, engines and components
      WHITELIST.include?(logical)
    end

    private

    STATIC_EXTENSIONS = /\.(?:png|jpe?g|gif|svg|ico|webp|woff2?|ttf|eot|otf)\z/i

    WHITELIST = Set.new(%w[
      application.js
      admin.js
      admin/custom_colors.js
      base.js
      weby_pages.js
      weby_sessions.js
      error_pages.js
      help_center.js
      albums.form.js
      albums.photos.js
      components.form.js
      extended.form.js
      image_size_picker.js
      menus.index.js
      notifications.form.js
      pages.admin.index.js
      pages.form.js
      pages.index.js
      repositories.crop.js
      repositories.index.js
      repositories.new.js
      repository.dialog.js
      roles.index.js
      search_action.js
      searches.js
      settings.index.js
      sites.form.js
      skins.js
      statistics.index.js
      styles.form.js
      target.dialog.js
      users.enrole.js
      users.enroled.js
      init/codemirror.js
      init/datetime.js
      init/sortable.js
      init/tinymce.js
      toastui-editor-all.min.js
      toastui-editor-pt-br.js
      jquery.tagcanvas.min.js
      fullcalendar.js
      alternative.js
      jornal.js
      level2.js
      level3.js
      portal.js
      ufg2.js
      calendar/events.form.js
      calendar/events.index.js
      feedback/admin.groups.index.js
      journal/admin.news.fronts.js
      journal/admin.news.index.js
      journal/admin.news.newsletter.js
      journal/news.form.js
      journal/news.index.js
      sticker/admin.banners.fronts.js
      sticker/admin.banners.index.js
      albums_list.js
      auto_translate.js
      changeContrast.js
      jquery.flexslider-photo_slider.js
      lightbox-photo_slider.js
      news_as_home.js
      photo_slider.js
      show.js
      application.css
      weby_pages.css
      weby_sessions.css
      weby-assets.css
      webybar.css
      help_center.css
      auto_translate.css
      banner_list_flexslider.css
      cropper.css
      datetime.css
      fullcalendar.css
      image_size_picker.css
      maxi_layout.css
      mini_layout.css
      repository_search.css
      search_results.css
      sortable.css
      target.dialog.css
      toastui-editor.min.css
      shared/contrast_black.css
      shared/contrast_blue.css
      shared/contrast_yellow.css
      alternative.css
      jornal.css
      level2.css
      level3.css
      portal.css
      this2.css
      ufg.css
      ufg2.css
      breadcrumb.css
      feed.css
      flexslider-photo_slider.css
      institutional_links.css
      lightbox-photo_slider.css
      menu_accessibility.css
      menu_i18n.css
      news_as_home.css
      old_gov_bar.css
      photo_slider.css
      search_box.css
    ]).freeze

  end
end
