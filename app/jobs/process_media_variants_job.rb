class ProcessMediaVariantsJob < ApplicationJob
  queue_as :media_processing
  retry_on StandardError, wait: :polynomially_longer, attempts: 3

  SUPPORTED_MODELS = {
    'Repository' => Repository,
    'AlbumPhoto' => AlbumPhoto
  }.freeze

  def perform(model_name, record_id, generate_webp: true, reprocess_legacy: false)
    klass = SUPPORTED_MODELS[model_name.to_s]
    return if klass.nil?

    record = klass.unscoped.find_by(id: record_id)
    return if record.nil?

    Weby::MediaVariantProcessor.process!(
      record,
      generate_webp: generate_webp,
      reprocess_legacy: reprocess_legacy
    )
  end
end
