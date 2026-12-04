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

    def self.should_compile? path
      BLACKLIST.each do |black|
        return false if path.to_s.match(black)
      end
      #puts path
      return true
    end

    private

    BLACKLIST = [
        /^codeMirror\//,
        /^datetimepicker\//,
        /^fileupload\//,
        /^floatthead\//,
        /jquery\.cookie\.js/,
        /jquery\.lightbox\_me\.js/,
        /jquery\.nivo\.slider\.pack\.js/,
        /nestedsortable\/jquery\.ui\.nestedSortable\.js/,
        /rgbcolor\.js/,
        /google\/lato\.css/,
        /jquery\.datetimepicker\./,
        /select2\-bootstrap\.css/,
        /^daterangepicker/,
        /^moment(\/|\.js)/,
        #/^fullcalendar/,
        /font\-awesome\.css/,
        /^cropper\.js/,
        /^d3(\.min)?\.js/,
        /^select2/,
        /bootstrap/,
        /^jquery(\.ui\.|\.min\.js|\_ujs\.js|\-ui)/,
        /^@?playwright/,
        /^_/
      ]

  end
end
