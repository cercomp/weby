# coding: utf-8
class Sites::Admin::UsersController < ApplicationController
  before_action :require_user
  #before_action :is_admin, only: :create_subsite_local_admin
  before_action :check_authorization
  serialization_scope :view_context

  respond_to :html, :xml
  helper_method :sort_column

  def change_roles
    params[:role_ids] ||= []
    if params.dig(:user, :id).present?
      require_role = params[:user][:id].is_a? Array # Require role when param user[id] is array - from enrole form
      if !require_role || (require_role && params[:role_ids].present?)
        [params[:user][:id]].flatten.each do |user_id|
          user = User.find(user_id)
          roles_before = user.roles.where(site: current_site).map(&:name).sort
          # Clean the roles of an user in a site
          user.roles.delete(user.roles.where(site: current_site))
          user.role_ids += params[:role_ids]
          roles_after = user.roles.where(site: current_site).reload.map(&:name).sort
          if roles_before != roles_after
            record_activity(
              'changed_site_roles',
              user,
              differences: { 'site_roles' => [roles_before.join(', '), roles_after.join(', ')] }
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

  def create_local_admin_role
    user_param = params[:user]
    raw_ids = user_param.is_a?(ActionController::Parameters) || user_param.is_a?(Hash) ? user_param[:id] : nil
    user_ids = Array(raw_ids).flatten.map(&:to_s).reject(&:blank?).uniq

    if user_ids.present?
      admin_role = current_site.find_or_create_local_admin_role!
      user_ids.each do |user_id|
        user = User.find_by(id: user_id)
        next unless user

        unless user.role_ids.include?(admin_role.id)
          user.roles << admin_role
          record_activity(
            'granted_local_admin',
            user,
            differences: { 'local_admin' => ['Não', 'Sim'] }
          )
        end
      end
    else
      #flash[:notice] = t('.select_user')
    end
    redirect_to action: "manage_roles", anchor: "adms"
  end

  # DEACTIVADED
  ### global admin only
  # def create_subsite_local_admin
  #   user_id = params[:id]
  #   user = User.find(user_id)
  #   subsites = current_site.subsites.active
  #   subsites.each do |subsite|
  #     admin_role = subsite.find_or_create_local_admin_role!
  #     user.roles << admin_role unless user.role_ids.include?(admin_role.id)
  #   end
  #   flash[:notice] = "Adicionado em #{subsites.size} subsites"
  #   redirect_to action: "manage_roles", anchor: "adms"
  # end

  def destroy_local_admin_role
    user_id = params[:id]
    admin_role = current_site.roles.find_by(permissions: "Admin")
    user = User.find(user_id)
    if admin_role && user.role_ids.include?(admin_role.id)
      user.role_ids -= [admin_role.id]
      record_activity(
        'revoked_local_admin',
        user,
        differences: { 'local_admin' => ['Sim', 'Não'] }
      )
    end
    redirect_to action: "manage_roles", anchor: "adms"
  end

  def manage_roles
    # User that have a role and are not ADMIN
    @site_users = User.no_admin.by_site(current_site).includes(:roles).order('users.first_name asc')
    # Users that are site admins
    @site_admins = User.no_admin.local_admin(current_site).order('users.first_name asc')
    # Search for the roles (global/site)
    #deprecated
    # @roles = current_site.roles.order('id').no_local_admin
    @roles = current_site.roles.no_local_admin
    reorder_roles_by_hierarchy
    # When it is asked to manage a role
    @user = User.find(params[:user_id]) if params[:user_id]

    #deprecated
    # Select the users that are not ADMIN
    # @users = User.no_admin
    # Users that do not have a role and are not ADMIN
    #@users_unroled = User.actives.no_admin.by_no_site(current_site).order('users.first_name asc')
  end

  def search
    sort = params[:query].present? ? 'users.first_name asc' : 'users.updated_at desc'
    users = User.actives.no_admin
      .by_no_site(current_site) # users that don't have a role on current_site already
      .order(sort)
      .login_or_name_like(params[:query])
      .limit(50)
    msg = users.blank? ? t('.no_user_found') : 'ok'
    render json: users, root: 'users', each_serializer: UserEnroleSerializer, meta: { message: msg }
  end

  def set_preferences
    if params[:contrast].present?
      current_user.preferences['contrast'] = params[:contrast]
      current_user.save
    end
    render json: {ok: true}
  end

  # Method to reorder roles based on a predefined hierarchy
  def reorder_roles_by_hierarchy
    hierarchy_order = ['Gestor', 'Gerente', 'Editor-Chefe', 'Redator']
    @roles = @roles.sort_by { |role| hierarchy_order.index(role.name) || Float::INFINITY }
  end

end
