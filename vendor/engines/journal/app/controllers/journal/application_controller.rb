module Journal
  class ApplicationController < ::ApplicationController
    include ApplicationHelper

    def sort
#      Journal::News.includes(:sites, :user, :image)
#      .where('journal_news.site_id = :site OR journal_news_sites.site_id = :site', site: site.id).available_fronts
#      .order("#{order_by} #{direction}").page(page_param).per(quant)

      @ch_pos = Journal::NewsSite.where(site_id: current_site.id).front.where(journal_news_id: params[:id_moved]).first
      return head(:ok) unless @ch_pos

      ch_position = @ch_pos.position.to_i
      increment = 1
      # In case it was moved to the end of the list or the end of a page (when paginated)
      if params[:id_after].to_s == '0'
        @before = Journal::NewsSite.where(site_id: current_site.id).where(journal_news_id: params[:id_before]).first
        return head(:ok) unless @before

        before_position = @before.position.to_i
        range_scope = Journal::NewsSite.where(site_id: current_site.id).front.where('position < ? AND position >= ?', ch_position, before_position)
        new_pos = before_position
      else
        @after = Journal::NewsSite.where(site_id: current_site.id).where(journal_news_id: params[:id_after]).first
        return head(:ok) unless @after

        after_position = @after.position.to_i
        # In case it was moved from top to bottom
        if ch_position > after_position
          range_scope = Journal::NewsSite.where(site_id: current_site.id).front.where('position < ? AND position > ?', ch_position, after_position)
          new_pos = after_position + 1
          # In case it was moved from bottom to top
        else
          increment = -1
          range_scope = Journal::NewsSite.where(site_id: current_site.id).front.where('position > ? AND position <= ?', ch_position, after_position)
          new_pos = after_position
        end
      end
      range_scope.update_all("position = position + (#{increment})")
      @ch_pos.update_attribute(:position, new_pos)
      head :ok
    end

    def load_extension
      @extension = current_site.extensions.find_by(name: 'journal')
    end

    def find_news
      if params[:id].to_s.match(/^\d+\-?/)
        @news = current_site.news.find_by(id: params[:id].to_i)
      else
        @news = current_site.news.find_by(slug: params[:id])
      end
      render_404 unless @news
    end
  end
end
