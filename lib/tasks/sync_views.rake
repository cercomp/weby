namespace :weby do
  desc 'Sincroniza os contadores de visualizacoes bufferizados no Redis para o banco PostgreSQL'
  task sync_views: :environment do
    unless Weby.redis
      puts 'Redis nao configurado. Nada para sincronizar.'
      next
    end

    results = Weby::ViewsSyncService.sync_all!
    results.each do |model_name, synced|
      puts "Sincronizado #{model_name}: #{synced} visualizacoes."
    end

    puts 'Sincronizacao de visualizacoes concluida com sucesso.'
  end
end
