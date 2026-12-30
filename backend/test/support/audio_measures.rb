# Measures audio by its samples, so tests check what is heard.
module AudioMeasures
  # Samples from -1 to 1, from the first channel.
  def samples(asset, rate: 24_000)
    asset.blob.open { file_samples(_1.path, rate:) }
  end

  def file_samples(path, rate: 48_000)
    output, status = Open3.capture2("ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-af", "pan=mono|c0=c0", "-ar", rate.to_s, "-")
    assert status.success?
    output.unpack("e*")
  end

  def loudness_db(samples) = 10 * Math.log10(samples.sum { _1 * _1 } / samples.size + 1e-12)
end
