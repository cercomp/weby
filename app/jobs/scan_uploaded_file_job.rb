class ScanUploadedFileJob < ApplicationJob
  queue_as :media_processing

  def perform(file_path, model_name = nil, record_id = nil)
    result = Weby::AntivirusScanner.scan_file(file_path)

    if result[:status] == :infected
      Rails.logger.error(
        "[AntivirusScanner] INFECTED file detected model=#{model_name} id=#{record_id} detail=#{result[:detail]}"
      )
      FileUtils.rm_f(file_path) if file_path.present? && File.file?(file_path)
    end

    result
  end
end
