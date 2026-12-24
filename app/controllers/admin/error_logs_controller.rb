# coding: utf-8
class Admin::ErrorLogsController < ApplicationController
  before_action :require_user
  before_action :is_admin
  respond_to :html, :js

  def index
    @error_logs = ErrorLog
      .includes(:site, :user)
      .search(params[:search])
      .by_site_id(params[:site_id])
      .by_exception_class(params[:exception_class])
      .by_date_range(params[:start_date], params[:end_date])
      .order(created_at: :desc)
      .page(params[:page])
      .per(params[:per_page] || per_page_default)

    load_filters
  end

  def show
    @error_log = ErrorLog.find_by(id: params[:id]) || ErrorLog.find_by!(error_code: params[:id])
  end

  def destroy
    @error_log = ErrorLog.find(params[:id])
    @error_log.destroy
    flash[:success] = t('destroyed_param', param: @error_log.error_code, default: "Registro #{@error_log.error_code} removido")

    redirect_to admin_error_logs_path
  end

  def clear_old
    days = (params[:days].presence || 90).to_i
    days = 90 if days <= 0
    deleted = ErrorLog.prune_older_than!(days)
    flash[:success] = t('.cleared_old', count: deleted, days: days, default: "#{deleted} registro(s) com mais de #{days} dias removido(s).")

    redirect_to admin_error_logs_path
  end

  private

  def load_filters
    @exception_classes = ErrorLog.distinct.order(:exception_class).pluck(:exception_class)
    @sites_list = Site.order(:title, :name)
  end
end
