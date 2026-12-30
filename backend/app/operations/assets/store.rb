module Assets
  # Uploads a local file, then yields so the caller can record it as an asset in its own
  # transaction. The upload is removed again unless the block returns true.
  class Store
    Upload = Data.define(:blob, :mime_type, :info, :sha256) do
      def record!(workspace_id:, kind:, provenance:, licensing:)
        Asset.create!(workspace_id:, blob:, kind:, mime_type:, codec: info.codec, duration_ms: info.duration_ms,
                      sample_rate: info.sample_rate, channels: info.channels, byte_size: blob.byte_size, sha256:,
                      provenance:, licensing:)
      end
    end

    # info describes the audio. Pass it when the file is not audio itself, but contains it.
    def self.call(path:, filename:, mime_type:, info: AudioProcessing::Probe.file(path))
      sha256 = Digest::SHA256.file(path).hexdigest
      blob = File.open(path, "rb") do |io|
        ActiveStorage::Blob.create_and_upload!(io:, filename:, content_type: mime_type, identify: false)
      end
      recorded = yield Upload.new(blob:, mime_type:, info:, sha256:)
    ensure
      blob.purge if blob && !recorded
    end
  end
end
