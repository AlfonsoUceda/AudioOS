# Measures audio by its samples, so tests check what is heard.
module AudioMeasures
  # Samples from -1 to 1, mixed to mono.
  def samples(asset, rate: 24_000)
    asset.blob.open do |file|
      output, status = Open3.capture2("ffmpeg", "-v", "error", "-i", file.path, "-f", "f32le", "-ac", "1", "-ar", rate.to_s, "-")
      assert status.success?
      output.unpack("e*")
    end
  end

  def loudness_db(samples) = 10 * Math.log10(samples.sum { _1 * _1 } / samples.size + 1e-12)
end
