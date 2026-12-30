class Sites::Admin::Menus::MenuItemsController < ApplicationController
  before_action :get_current_menu
  before_action :require_user
  before_action :check_authorization

  include ActsToToggle

  respond_to :html, :xml, :js

  def index
    redirect_to site_admin_menus_path(menu: @menu.id)
  end

  def show
    redirect_to site_admin_menus_path(menu: @menu.id)
  end

  def new
    @menu_item = @menu.menu_items.new_or_clone(params[:copy_from], parent_id: params[:parent_id])
    @menu_item_parent = @menu_item.parent
    render :new, layout: false if params[:drawer].to_s == '1'
  end

  def create
    @menu_item = @menu.menu_items.new(menu_item_params)
    @menu_item.position = @menu.menu_items.where(parent_id: @menu_item.parent_id).maximum(:position).to_i + 1

    if @menu_item.save
      record_activity('created_menu_item', @menu_item)
      if params[:drawer].to_s == '1'
        render json: { ok: true, id: @menu_item.id, title: @menu_item.title, publish: @menu_item.publish }
      else
        flash[:success] = t('successfully_created')
        redirect_to site_admin_menus_path(menu: @menu.id)
      end
    else
      @menu_item_parent = @menu_item.parent
      if params[:drawer].to_s == '1'
        render action: :new, layout: false, status: :unprocessable_entity
      else
        render action: :new
      end
    end
  end

  def edit
    @menu_item = @menu.menu_items.find(params[:id])
    render :edit, layout: false if params[:drawer].to_s == '1'
  end

  def update
    @menu_item = @menu.menu_items.find(params[:id])
    if @menu_item.update(menu_item_params)
      record_activity('updated_menu_item', @menu_item)
      if params[:drawer].to_s == '1'
        render json: { ok: true, id: @menu_item.id, title: @menu_item.title, publish: @menu_item.publish }
      else
        flash[:success] = t('successfully_updated')
        redirect_to site_admin_menus_path(menu: @menu.id)
      end
    elsif params[:drawer].to_s == '1'
      render action: :edit, layout: false, status: :unprocessable_entity
    else
      render action: :edit
    end
  end

  def destroy
    @menu_item = @menu.menu_items.find(params[:id])
    message = {error: t('error_destroying_object')}
    if @menu_item.destroy
      record_activity('destroyed_menu_item', @menu_item)
      message = {success: t('successfully_deleted')}
    end
    redirect_back(flash: message, fallback_location: site_admin_menus_path(menu: @menu.id))
  end

  def destroy_many
    @menu.menu_items.where(id: params[:ids].split(',')).each do |menu_item|
      if menu_item.destroy
        record_activity('destroyed_menu_item', menu_item)
        flash[:success] = t('successfully_deleted')
      end
    end
    redirect_back(fallback_location: site_admin_menus_path(menu: @menu.id))
  end

  # Altera a ordenação do menu
  def change_order
    @menu_item = @menu.menu_items.find(params[:id])
    @menu_item.update_positions(params[:menu_item])
    head :ok
  end

  # Renomeia rapidamente o título do item no idioma atual
  def rename
    @menu_item = @menu.menu_items.find(params[:id])
    new_title = params[:title].to_s.strip
    if new_title.blank?
      render json: { ok: false, error: t('sites.admin.menus.index.rename_empty') }, status: :unprocessable_entity
      return
    end

    locale = Locale.find_by(name: current_locale.to_s)
    i18n = @menu_item.i18ns.find_or_initialize_by(locale_id: locale&.id)
    i18n.title = new_title

    if i18n.save
      @menu.touch
      record_activity('updated_menu_item', @menu_item)
      render json: { ok: true, id: @menu_item.id, title: new_title }
    else
      render json: { ok: false, error: i18n.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  # Altera o menu de um item de menu, e todos seus descendentes
  def change_menu
    @menu_item = @menu.menu_items.find(params[:id])
    @menu_item.position = MenuItem.where('menu_id = ? AND parent_id is NULL', params[:new_menu_id]).maximum(:position).to_i + 1
    @menu_item.menu_id = params[:new_menu_id]
    @menu_item.parent_id = nil
    @menu_item.save!
    head :ok
  end

  private

  def get_current_menu
    @menu = current_site.menus.find(params[:menu_id])
  end

  def resource
    get_resource_ivar || set_resource_ivar(@menu.menu_items.find(params[:id]))
  end

  def menu_item_params
    params.require(:menu_item).permit(:url, :target_id, :parent_id, :target_type, :new_tab,
                                      :publish, :html_class, { i18ns_attributes: [:id, :locale_id, :title, :description] })
  end
end
