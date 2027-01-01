class Sites::ComponentsController < ApplicationController
  layout false #:choose_layout
  respond_to :html, :xml, :js

  def show
    skin = @current_skin || current_site&.active_skin
    return head :not_found unless skin&.persisted?

    @component = Weby::Components.factory(skin.components.find(params[:id]))
  end
end
