require "open3"

module AudioProcessing
  # Reads technical metadata from the audio itself with ffprobe, instead of trusting the provider.
  class Probe
    Info = Data.define(:codec, :sample_rate, :channels, :duration_ms)

    def self.call(bytes)
      Tempfile.create("probe", binmode: true) do |copy|
        copy.write(bytes)
        copy.flush
        file(copy.path)
      end
    end

    def self.file(path)
      output, status = Open3.capture2(
        "ffprobe", "-v", "error", "-protocol_whitelist", "file", "-select_streams", "a:0",
        "-show_entries", "stream=codec_name,sample_rate,channels:format=duration", "-of", "json", path,
        err: File::NULL
      )
      parse(output, status)
    end

    def self.parse(output, status)
      raise InvalidAudio, "The provider returned a file that is not readable audio." unless status.success?

      data = JSON.parse(output)
      stream = data["streams"]&.first or raise InvalidAudio, "The provider returned a file without audio."
      duration_ms = (data.dig("format", "duration").to_f * 1000).round
      raise InvalidAudio, "The provider returned empty audio." unless duration_ms.positive?

      Info.new(codec: stream["codec_name"], sample_rate: stream["sample_rate"].to_i, channels: stream["channels"], duration_ms:)
    end
    private_class_method :parse
  end
end
