class Skin < ApplicationRecord

  belongs_to :site

  has_many :components, dependent: :destroy
  has_many :root_components, -> { order(:position).where("place_holder !~ '^\\d*$'") }, class_name: 'Component'
  has_many :styles, -> { order('styles.position DESC') }, dependent: :destroy


  def base_theme
    Weby::Themes.theme(theme)
  end

  def layout
    base_theme.layout.merge(attributes[:layout].to_h)
  end

  #def components
  #  base_theme.components.merge(attributes[:components].to_h)
  #end

  def self.import(attrs, options = {})
    return attrs.each { |attr| import attr, options } if attrs.is_a? Array

    attrs = attrs.dup
    attrs = attrs['skin'] if attrs.key? 'skin'

    styles = attrs.delete('styles')
    components = attrs.delete('root_components')

    attrs.except!('id', 'created_at', 'updated_at', 'site_id', '@type', 'type')

    #search if this skin already exist
    skin = self.find_by theme: attrs['theme'], site_id: options[:site_id]
    if skin
      skin.update(attrs)
      #!!
      skin.components.destroy_all
      skin.styles.destroy_all

      newskin = skin
    else
      newskin = self.create!(attrs)
    end

    newskin.styles.import(styles)
    newskin.components.import(components, site_id: options[:site_id], import_context: options[:import_context])
  end

  def components_yml
    list = root_components.group_by(&:place_holder)
    list = list.map do |place, comps|
      [
        place,
        comps.map.with_index do |comp, idx|
          json = comp.as_json(only: [:name, :alias, :position, :publish, :settings])
          json['position'] = idx+1
          parse_component_hash(json)
        end
      ]
    end.to_h.to_yaml
  end

  def variables_map
    self.variables = '{}' if self.variables.blank?
    Weby::SafeHashSerializer.parse(variables)
  end

  def get_variable name
    variables_map[name]
  end

  def get_variable_config name
    get_all_color_options(name)[get_variable(name)]
  end

  def set_variable name, value
    vars = variables_map
    vars[name] = value
    self.variables = Weby::SafeHashSerializer.dump(vars)
  end

  def get_custom_colors(variable_name)
    vars = variables_map
    vars["#{variable_name}_custom"] || {}
  end

  # Adiciona cor customizada na estrutura de custom_colors (persistida em variables)
  def add_custom_color(variable_name, color_value, custom_key = nil)
    vars = variables_map
    vars["#{variable_name}_custom"] ||= {}
    # Gera um id único se não fornecido
    custom_key ||= "#{variable_name}_custom"
    vars["#{variable_name}_custom"][custom_key] = {
      'main' => color_value,
      'sub' => color_value,
      'group' => 'custom'
    }
    self.variables = Weby::SafeHashSerializer.dump(vars)
    save!
  end

  def remove_custom_color(_variable_name, color_name)
    vars = variables_map
    vars["#{_variable_name}_custom"] ||= {}
    vars["#{_variable_name}_custom"].delete(color_name)
    self.variables = Weby::SafeHashSerializer.dump(vars)
    save!
  end

  def get_all_color_options(variable_name)
    # Combina cores do tema com cores personalizadas persistidas em variables['custom_colors']
    theme_colors = base_theme.variables[variable_name].to_h.fetch('values', {})
    custom_colors = get_custom_colors(variable_name)
    theme_colors.merge(custom_colors)
  end

  private

  def parse_component_hash json
    json.stringify_keys!
    json.delete('alias') if json['alias'].blank?
    case json['name']
    when 'menu'
      sett = Weby::SafeHashSerializer.parse(json['settings'], indifferent: true)
      sett[:menu_id] = "%{menu_id}"
      json['settings'] = Weby::SafeHashSerializer.dump(sett)
      json['menu'] = {'name' => 'Principal'}
    when 'subsite_front_news'
      sett = Weby::SafeHashSerializer.parse(json['settings'], indifferent: true)
      sett.delete(:sel_site)
      json['settings'] = Weby::SafeHashSerializer.dump(sett)
    when 'image'
      sett = Weby::SafeHashSerializer.parse(json['settings'], indifferent: true)
      sett.delete(:repository_id)
      json['settings'] = Weby::SafeHashSerializer.dump(sett)
    when 'news_as_home'
      json['page'] = {'title' => 'Título', 'text' => 'Texto'}
    end
    if json['children'].blank?
      json.delete('children')
    else
      json['children'] = json['children'].map.with_index do |child, idx|
        parsed = parse_component_hash(child)
        parsed['position'] = idx+1
        parsed
      end
    end
    json
  end

end
