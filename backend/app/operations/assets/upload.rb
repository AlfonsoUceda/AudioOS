module Assets
  # Accepts an audio file from a person or application. The original is kept exactly as it came.
  class Upload
    MAX_BYTES = 200.megabytes
    MAX_DURATION = 1.hour
    # What both FFmpeg and browsers can read, by the name of FFmpeg's reader. The file itself
    # decides, not its name. Playlists and other formats that point to further files must stay out.
    Format = Data.define(:mime_type, :extension)
    FORMATS = {
      "wav" => Format.new(mime_type: "audio/wav", extension: "wav"),
      "mp3" => Format.new(mime_type: "audio/mpeg", extension: "mp3"),
      "flac" => Format.new(mime_type: "audio/flac", extension: "flac"),
      "ogg" => Format.new(mime_type: "audio/ogg", extension: "ogg"),
      "mov" => Format.new(mime_type: "audio/mp4", extension: "m4a")
    }.freeze
    CODECS = /\A(pcm_(u8|[sf]\d+le)|mp3|flac|vorbis|opus|aac)\z/

    # terms: under which licence the audio may be used, in the uploader's words. Optional.
    def self.call(workspace:, user:, path:, filename:, terms: nil)
      refuse("file_too_large", "A file can have at most #{MAX_BYTES / 1.megabyte} MB.") if File.size(path) > MAX_BYTES
      terms = terms.to_s.delete("\u0000").strip
      refuse("invalid_request", "The licence is limited to 500 characters.") if terms.length > 500

      info = probe(path)
      if info.duration_ms > MAX_DURATION.in_milliseconds
        refuse("audio_too_long", "A file can last at most #{MAX_DURATION.in_minutes.to_i} minutes.")
      end
      name = File.basename(filename.to_s.scrub.tr("\\", "/").delete("\u0000"), ".*").strip.first(150).presence || "audio"
      record(workspace:, user:, path:, name:, info:, terms:)
    end

    def self.probe(path)
      info = AudioProcessing::Probe.file(path, formats: FORMATS.keys)
      return info if info.codec.match?(CODECS) && info.channels.in?(1..2)

      refuse("invalid_audio", "Upload mono or stereo audio. Convert this file to WAV or MP3 first.")
    rescue AudioProcessing::InvalidAudio
      refuse("invalid_audio", "This file could not be read as audio. Upload WAV, MP3, FLAC, OGG or M4A.")
    end

    def self.record(workspace:, user:, path:, name:, info:, terms:)
      format = FORMATS.fetch(info.format)
      asset = nil
      Store.call(path:, filename: "#{name}.#{format.extension}", mime_type: format.mime_type, info:) do |stored|
        asset = stored.record!(workspace_id: workspace.id, kind: "uploaded_audio",
                               provenance: { source: "upload", uploaded_by_id: user.id, filename: name },
                               licensing: { "terms" => terms.presence || "Not stated by the uploader." })
      end
      Rails.event.notify("audioos.asset.uploaded", asset_id: asset.id, byte_size: asset.byte_size, duration_ms: asset.duration_ms)
      asset
    end

    def self.refuse(code, message) = raise(DomainError.new(code, message))
    private_class_method :probe, :record, :refuse
  end
end
