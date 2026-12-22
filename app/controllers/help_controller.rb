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
