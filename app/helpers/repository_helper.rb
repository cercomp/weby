module RepositoryHelper
  attr_accessor :file, :format, :options, :size, :thumbnail

  #
  # Returns the image's HTML
  def weby_file_view(file, format, width = nil, height = nil, options = {}, fallback = false)
    options[:as] ||= 'link'
    @file, @format, @width, @height, @options = file, format, width, height, options
    if @file
      make_thumbnail!
      send("#{@options[:as]}_viewer")
    elsif fallback
      img_opt = {}
      img_opt[:alt] = @options[:alt] if @options[:alt]
      img_opt[:title] = @options[:title] if @options[:title]
      size = style_for_dimension @width, @height
      img_opt[:style] = @options[:style] ? "#{@options[:style]}#{size}" : size
      img_opt[:id] = @options[:id] if @options[:id]
      raw image_tag(empty_mime, img_opt)
    end
  end

  # Input: Site object
  # Output: Returns all the MIME types of an site files
  def load_mime_types(site, only = [])

    if @site
      mime_types = site.repositories.
        content_file(only).
        map { |t| t.archive_content_type }.
        tap { |mime_type| mime_type.uniq! }.
        tap { |mime_type| mime_type.delete('') }.
        map! { |m| m.split('/') }.sort
    else
      mime_types = Repository.all.
      content_file(only).
      map { |t| t.archive_content_type }.
      tap { |mime_type| mime_type.uniq! }.
      tap { |mime_type| mime_type.delete('') }.
      map! { |m| m.split('/') }.sort
    end
    hash = Hash.new { |subhash, key| subhash[key] = Array.new }

    mime_types.each do  |type, subtype|
      hash[type] << [subtype, "#{type}/#{subtype}"]
    end

    hash
  end

  # Used to include a partial in order to search for images
  def repository_dialog
    content_for :body_end do
      @repo_included = @repo_included.to_i + 1
      render('sites/admin/repositories/repository_search') if @repo_included == 1
    end
  end

  def repository_search(link_title, place_name, field_name, selected, options = {})
    options[:file_types] = [options[:file_types]].flatten

    options.merge!(link_title: link_title,
                   place_name: place_name,
                   field_name: field_name,
                   selected: selected)
    repository_dialog
    render 'sites/admin/repositories/link_to_add_files', options
  end

  def link_to_add_files(local_assigns)
    if  local_assigns[:multiple]
      render 'sites/admin/repositories/link_to_add_files_multiple', local_assigns
    else
      render 'sites/admin/repositories/link_to_add_files_uniq', local_assigns
    end
  end

  private
  def make_thumbnail!
    # @file.reprocess -- Removed in order to use several back-ends
    if file.archive_content_type.empty?
      @thumbnail = empty_mime
    else
      if mime_type.first == 'image'
        @format = :o if mime_type.last.include?('svg')

        @thumbnail = @file.respond_to?(:archive_url) ? @file.archive_url(@format) : @file.archive.url(@format)
      else
        @thumbnail = mime_image
      end
    end
  end

  def link_if_viewer
    if @options[:url]
      @link_title = @options[:title].presence || guess_title_by(@options[:url])
      link_to(image_viewer, @options[:url],
                target: @options[:target],
                data: @options[:data],
                title: @link_title,
                class: @options[:link_class])
    else
      image_viewer
    end
  end

  def link_viewer
    @link_title = if @options[:url]
      @options[:title].presence || guess_title_by(@options[:url])
    else
      t('link_to_file')
    end
    default_url = @file.respond_to?(:archive_url) ? @file.archive_url : @file.archive.url
    raw link_to(image_viewer, @options[:url] || default_url,
                target: @options[:target],
                data: @options[:data],
                title: @link_title,
                class: @options[:link_class])
  end

  def image_viewer
    img_opt = {
      alt: @file.description,
      title: @link_title.present? ? nil : (@options[:title].presence || @file.title),
      loading: @options.fetch(:loading, 'lazy'),
      decoding: @options.fetch(:decoding, 'async')
    }
    size = style_for_dimension @width, @height
    img_opt[:style] = @options[:style] ? "#{@options[:style]}#{size}" : size
    img_opt[:id] = @options[:id] if @options[:id]
    img_opt[:class] = @options[:image_class] if @options[:image_class]
    img_opt[:data] = @options[:data] if @options[:data].present?
    img_opt[:aria] = @options[:aria] if @options[:aria].present?
    begin
      img_html = image_tag(@thumbnail, img_opt)
      image = if serve_webp_for?(@file, @format, @thumbnail, @options)
                source_tag = build_webp_source_tag(@file, @format, @thumbnail, @width, @options)
                content_tag(:picture) do
                  safe_join([source_tag, img_html])
                end
              else
                img_html
              end
    rescue
      image = image_tag(empty_mime, img_opt)
    end

    raw image
  end

  def build_webp_source_tag(file, format, thumbnail_url, width, opts = {})
    effective = file.respond_to?(:effective_style) ? file.effective_style(format) : format.to_sym
    if %i[m g].include?(effective) &&
       file.respond_to?(:archive_url) &&
       file.respond_to?(:webp_available_for?) &&
       file.webp_available_for?(:m) &&
       file.webp_available_for?(:g)
      m_webp = webp_derivative_url(file.archive_url(:m))
      g_webp = webp_derivative_url(file.archive_url(:g))
      sizes = opts[:sizes].presence || (width.to_i.positive? ? "#{width.to_i}px" : '(max-width: 768px) 100vw, 800px')
      tag.source(srcset: "#{m_webp} 800w, #{g_webp} 1600w", sizes: sizes, type: 'image/webp')
    else
      tag.source(srcset: webp_derivative_url(thumbnail_url), type: 'image/webp')
    end
  end

  def serve_webp_for?(file, format, thumbnail_url, opts = {})
    return false if ENV.fetch('WEBY_SERVE_WEBP', 'true') == 'false'
    return false if opts[:webp] == false
    return false if opts[:data].is_a?(Hash) && opts[:data][:contrast_src].present?
    return false if format.blank? || format.to_sym == :o
    return false unless file.respond_to?(:webp_available_for?) && file.webp_available_for?(format)
    return false if file.respond_to?(:image?) && !file.image?

    url = thumbnail_url.to_s
    return false if url.blank? || url.match?(/\.(webp|svg)(\?.*)?\z/i)

    true
  end

  def webp_derivative_url(url)
    url.to_s.sub(/\.[^.\/?#]+(\?.*)?\z/, '.webp\1')
  end

  def mime_type
    # FIX this FIX
    return 'application/pdf'.split('/') if @file.archive_file_name.match(/\.pdf$/) && @file.archive_content_type.match(/(\-download|save)$/)
    return 'application/msword'.split('/') if @file.archive_file_name.match(/\.doc$/) && @file.archive_content_type.match(/(\-download|save)$/)
    @file.archive_content_type.split('/')
  end

  def mime_image
    file = "mime_list/#{CGI.escape(mime_type.last)}.png"
    Weby::Assets.find_asset(file) ? file : empty_mime
  end

  def empty_mime
    'mime_list/VAZIO.png'
  end

  def full_image_url(repository)
    "http://#{request.host_with_port}#{repository.archive.url}"
  end

  def image_size_picker(form_builder)
    render partial: 'sites/admin/repositories/image_size_picker', locals: { f: form_builder }
  end

  def repository_partial
    %w(list thumbs).include?(session[:repository_view]) ?
    session[:repository_view] : 'thumbs'
  end

  def banners_partial
    %w(list thumbs).include?(session[:banners_view]) ?
    session[:banners_view] : 'list'
  end

  def format_for_custom(width, height, _repository)
    w = width.to_i
    h = height.to_i
    return :o if w <= 0 && h <= 0
    # Height-only custom sizing (e.g. panoramic banners) cannot safely infer width
    # from bounding-box variants without risking severe horizontal downscaling.
    return :o if w <= 0 && h > 0

    candidates = Repository.attachment_definitions[:archive][:styles].filter_map do |name, value|
      next unless value.is_a?(String) && value.match?(/\A\d+x\d+\z/)

      max_w, max_h = value.split('x').map(&:to_i)
      [name, max_w, max_h]
    end.sort_by { |_, max_w, max_h| max_w * max_h }

    candidates.each do |name, max_w, max_h|
      if h > 0
        return name if w <= max_w && h <= max_h
      else
        # Width-only: ensure even vertical/square images retain at least w pixels
        return name if w <= [max_w, max_h].min
      end
    end

    :o
  end

  def guess_title_by url
    common_pages.each do |static_page|
      return static_page[:title] if url.strip == static_page[:url]
    end
    case url.to_s
    when /^https?:\/\/(www\.)?ufg.br\/?$/
      'Portal UFG'
    when /^https?:\/\/(www\.)?sic\.ufg.br\/?$/
      'Portal Acesso à Informação'
    when /^\/feedback/
      'Fale Conosco'
    when /^https?:\/\/(www\.)?instagram\.com/
      'Instagram'
    when /^https?:\/\/(www\.)?facebook\.com/
      'Facebook'
    when /^https?:\/\/(www\.)?twitter\.com/
      'Twitter'
    when /^https?:\/\/(www\.)?linkedin\.com/
      'Linkedin'
    when /^https?:\/\/(www\.)?youtube\.com/
      'Youtube'
    when /^https?:\/\/(www\.)?tvufg\.org\.br/
      'TV UFG'
    when /^https?:\/\/(www\.)?radio\.ufg\.br\//
      'Rádio UFG'
    when main_app.site_url(subdomain: current_site)
      'Página Inicial'
    else
      nil
    end
  end

  def dimension_for_size(size)
    styles = Repository.attachment_definitions[:archive][:styles]
    key = size.to_sym
    key = { i: :t, l: :m }.fetch(key, key) unless styles.key?(key)
    dimension = styles[key]

    return dimension.delete_suffix('#').split('x') if dimension && dimension.match?(/\A\d+x\d+#?\z/)
  end

  def style_for_dimension(width, height)
    size = ''
    size << "width:#{width}px; " if width
    size << "height:#{height}px; " if height
    size
  end

  def news_image(file, format, width = nil, height = nil, options = {})
    if file.nil?
      img_opt = {}
      size = style_for_dimension width, height
      img_opt[:style] = options[:style] ? "#{options[:style]}#{size}" : size
      img_opt[:id] = options[:id] if options[:id]
      img_opt[:class] = options[:image_class] if options[:image_class]

      link_to image_tag('weby-logo.svg', img_opt), options[:url]
    else
      weby_file_view(file, format, width, height, options)
    end
  end

  def render_user_content str_or_object, options={}
    case str_or_object
    when String
      if ENV['STORAGE_HOST'].present?
        str_or_object = str_or_object.to_s.gsub(/="\/up\//, "=\"//#{ENV['STORAGE_HOST']}/#{ENV['STORAGE_BUCKET']}/up/")
      end
      str_or_object.html_safe
    when Journal::News, Page
      field = str_or_object.send(options[:field])
      if str_or_object.text_type == 'markdown'
        markdown_renderer.render(field).html_safe
      else
        render_user_content(field)
      end
    else
      ''
    end
  end

  def externalize_links(text, url)
    text.gsub(/(src|href)="\/([^\/])/, "\\1=\"#{url}\\2").html_safe
  end

  # Renders a progressive <picture> element with WebP source derivative when
  # available, falling back cleanly to the original image URL and lazy loading.
  def weby_responsive_image_tag(file, style = :m, options = {})
    return nil unless file

    fallback_url = file.respond_to?(:archive_url) ? file.archive_url(style) : file.image_url(style)
    img_opts = options.dup
    img_opts[:alt] ||= file.try(:description).presence || file.try(:title).presence || ''
    img_opts[:loading] ||= 'lazy'
    img_opts[:decoding] ||= 'async'

    return image_tag(fallback_url, img_opts) if style.to_sym == :o || fallback_url.to_s.match?(/\.(webp|svg)(\?.*)?\z/i)

    webp_url = webp_derivative_url(fallback_url)
    content_tag(:picture) do
      source = tag.source(srcset: webp_url, type: 'image/webp')
      img = image_tag(fallback_url, img_opts)
      safe_join([source, img])
    end
  end
end
