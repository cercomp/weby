class AddFrontsIndexToJournalNewsSites < ActiveRecord::Migration[8.1]
  def change
    add_index :journal_news_sites,
              [:site_id, :front, :position, :id],
              order: { position: :desc, id: :desc },
              name: 'index_journal_news_sites_on_site_front_position_id',
              if_not_exists: true
  end
end
