# coding: utf-8
class Admin::UsersController < ApplicationController
  include ActsToToggle

  before_action :require_user
  before_action :is_admin, except: [:new, :create]
  respond_to :html, :xml
  helper_method :sort_column
  serialization_scope :view_context

  def change_roles
    params[:role_ids] ||= []
    if params.dig(:user, :id).present?
      require_role = params[:user][:id].is_a? Array # Require role when param user[id] is array - from enrole form
      if !require_role || (require_role && params[:role_ids].present?)
        [params[:user][:id]].flatten.each do |user_id|
          user = User.find(user_id)
          roles_before = user.global_roles.map(&:name).sort
          # Clean the user's global roles
          user.roles.delete(user.global_roles)
          user.role_ids += params[:role_ids]
          user.roles.reload
          roles_after = user.global_roles.map(&:name).sort
          if roles_before != roles_after
            record_activity(
              'changed_global_roles',
              user,
              differences: { 'global_roles' => [roles_before.join(', '), roles_after.join(', ')] }
            )
          end
        end
      else
        #flash[:notice] = t('.select_role')
      end
    else
      #flash[:notice] = t('.select_user')
    end
    redirect_to action: "manage_roles"
  end

  def manage_roles
    # Usuários que possuem papel global e não são administradores
    @site_users = User.global_role.no_admin.includes(:roles).order('users.first_name asc')
    # Busca os papéis globais
    @roles = Role.globals
    reorder_roles_by_hierarchy
    # Quando a edição dos papeis é solicitada
    @user = User.find(params[:user_id]) if params[:user_id]

    #deprecated
    # Seleciona os todos os usuários que não são administradores
    #@users = User.no_admin
    # Todos os usuários menos os que não são administradores e possuem papeis globais
    # @users_unroled = User.order('users.first_name asc') - (User.admin + User.global_role)
  end

  def search
    sort = params[:query].present? ? 'users.first_name asc' : 'users.updated_at desc'
    users = User.no_admin
      .where.not(id: User.global_role.pluck(:id)) # users that don't have a global role already
      .order(sort)
      .login_or_name_like(params[:query])
      .limit(60)
    msg = users.blank? ? t('.no_user_found') : 'ok'
    render json: users, root: 'users', each_serializer: UserEnroleSerializer, meta: { message: msg }
  end

  def index
    @summary = Weby::AdminUsersFilter.summary_counts(User.all)
    @sites_for_filter = Site.active.order(:title, :name).pluck(:title, :name, :id).map do |title, name, id|
      ["#{title.presence || name} (#{name})", id]
    end
    @has_active_filters = Weby::AdminUsersFilter.active_filters?(params)

    filtered = Weby::AdminUsersFilter.apply(User.all, params)
    @users = Weby::AdminUsersFilter.apply_sort(filtered, sort: sort_column, direction: sort_direction)
      .includes(:roles, :auth_sources)
      .page(params[:page])
      .per(params[:per_page] || per_page_default)
  end

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)
    if @user.save
      flash[:success] = t('create_account_successful')
      record_activity('created_user', @user)
      redirect_to admin_user_path(@user)
    else
      flash[:error] = t('problem_create_account')
      render action: :new
    end
  end

  def show
    @user = User.find(params[:id])
    respond_with(:admin, @user)
  end

  def edit
    @user = User.find(params[:id])
    respond_with(:admin, @user)
  end

  def update
    @user = User.find(params[:id])
    if @user.update(user_params)
      record_activity('updated_user', @user)
      flash[:success] = t(user_params.include?(:email) ? 'updated_account_with_email' : 'updated_account')
    end
    respond_with(:admin, @user)
  end

  def destroy
    @user = User.find(params[:id])
    @user.destroy
    if @user.errors.full_messages.empty?
      flash[:success] = t('destroyed_param', param: @user.first_name)
      record_activity('destroyed_user', @user)
    else
      flash[:warning] = t('user_cant_be_deleted')
    end
    redirect_to admin_users_path
  end

  def destroy_auth_source
    @user = User.find(params[:id])
    auth_source = @user.auth_sources.find(params[:auth_source_id])
  
    if auth_source.present?
      auth_source_label = "#{auth_source.source_type}: #{auth_source.source_login}"
      auth_source.destroy
      record_activity(
        'destroyed_user_auth_source',
        @user,
        differences: { 'auth_source' => [auth_source_label, nil] }
      )
      redirect_to admin_user_path(@user), notice: 'O vínculo LDAP foi excluído com sucesso.'
    else
      Rails.logger.error("Vinculo LDAP não encontrado para o usuário ID: #{params[:id]}, auth_source_id: #{params[:auth_source_id]}")
      redirect_to admin_user_path(@user), notice: 'Usuário não possui Vínculo LDAP.'
    end
  end
  private

  def sort_column
    Weby::AdminUsersFilter.sanitize_sort_column(params[:sort])
  end

  def user_params
    params.require(:user).permit(:login, :email, :password, :password_confirmation, :first_name, :last_name, :phone, :mobile, :locale_id)
  end

  def toggle_attribute!
    return false unless Weby::AdminUsersFilter.can_toggle?(
      target_user: resource,
      current_user: current_user,
      field: params[:field]
    )

    field = params[:field].to_s
    if field == 'confirmed_at'
      before_val = resource.confirmed_at
      result = resource.update(confirmed_at: (before_val ? nil : Time.current))
      if result
        note = resource.confirmed_at.present? ? 'confirmed_user' : 'unconfirmed_user'
        record_activity(
          note,
          resource,
          differences: {
            'confirmed_at' => [
              ActivityRecord.format_value_for_diff(resource, 'confirmed_at', before_val),
              ActivityRecord.format_value_for_diff(resource, 'confirmed_at', resource.confirmed_at)
            ]
          }
        )
      end
      result
    else
      before_val = resource.send(field)
      result = resource.toggle!(field)
      if result
        after_val = resource.send(field)
        note = if field == 'is_admin'
                 after_val ? 'granted_global_admin' : 'revoked_global_admin'
               else
                 'updated_user'
               end
        record_activity(
          note,
          resource,
          differences: {
            field => [
              ActivityRecord.format_value_for_diff(resource, field, before_val),
              ActivityRecord.format_value_for_diff(resource, field, after_val)
            ]
          }
        )
      end
      result
    end
  end

  # Method to reorder roles based on a predefined hierarchy
  def reorder_roles_by_hierarchy
    hierarchy_order = ['Gestor', 'Gerente', 'Editor-Chefe', 'Redator']
    @roles = @roles.sort_by { |role| hierarchy_order.index(role.name) || Float::INFINITY }
  end
  
end
