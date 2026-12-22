# frozen_string_literal: true

require 'yaml'

class HelpController < ActionController::Base
  layout false

  DATA_PATH = Rails.root.join('config', 'help_center', 'guides.yml')

  def index
    data = self.class.load_data
    @guides = data.fetch('guides', []).map do |guide|
      copy = guide.dup
      copy['image_url'] = helpers.asset_path(copy['image']) if copy['image'].present?
      copy
    end
    @changelog = data.fetch('changelog', [])
    @initial_guide_id = params[:guide].to_s.presence

    expires_in 15.minutes, public: true if Rails.env.production?
  end

  def context
    data = self.class.load_data
    contexts = data.fetch('form_contexts', {})
    ctrl_path = params[:controller_path].to_s
    ctx = contexts[ctrl_path] || contexts['default']
    guide_id = ctx ? ctx['guide'] : nil
    guide = data.fetch('guides', []).find { |g| g['id'] == guide_id }

    if guide
      guide_copy = guide.dup
      guide_copy['image_url'] = helpers.asset_path(guide_copy['image']) if guide_copy['image'].present?
    end

    render json: {
      found: ctx.present?,
      controller_path: ctrl_path,
      screen_title: ctx ? ctx['title'] : 'Ajuda do painel',
      quick_tip: ctx ? ctx['quick_tip'] : nil,
      fields: ctx ? ctx['fields'] : [],
      guide: guide_copy,
      help_url: guide ? "#{help_center_path}?guide=#{ERB::Util.url_encode(guide['id'])}" : help_center_path
    }
  end

  def self.load_data
    if Rails.env.production?
      @cached_data ||= read_data
    else
      read_data
    end
  end

  def self.read_data
    YAML.safe_load(File.read(DATA_PATH), permitted_classes: [], aliases: false) || {}
  end

  def self.reset_cache!
    @cached_data = nil
  end
end
