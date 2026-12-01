# Dateien aus Active Storage nur über eigene, geprüfte Aktionen ausliefern (nie über öffentliche Blob-Adressen).
module SendsFiles
  extend ActiveSupport::Concern

  private
    def send_attachment(attachment, inline: false)
      send_data attachment.download, filename: attachment.filename.to_s, type: attachment.content_type,
                disposition: (inline ? "inline" : "attachment")
    end
end
