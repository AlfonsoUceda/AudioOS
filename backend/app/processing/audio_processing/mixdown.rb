module AudioProcessing
  # Mixes tracks of clips into one file, or writes its parts as separate files. All tracks start
  # together. The clips of a track follow each other, separated by a gap. Everything stays in
  # floating point until the final encoding, so no intermediate step can clip.
  class Mixdown
    # Bump when the same input starts to give different audio.
    VERSION = 1
    SAMPLE_RATE = 48_000
    # Leaves room for the peaks that lossy encoding adds.
    PEAK_LIMIT_DB = -1
    MAX_GAIN_DB = 30

    # A source file and the normalized effects to apply to it.
    Clip = Data.define(:path, :effects)
    Format = Data.define(:extension, :mime_type, :encoding)
    FORMATS = {
      "wav" => Format.new(extension: "wav", mime_type: "audio/wav", encoding: %w[-c:a pcm_s24le]),
      "flac" => Format.new(extension: "flac", mime_type: "audio/flac", encoding: %w[-c:a flac -sample_fmt s32]),
      "mp3" => Format.new(extension: "mp3", mime_type: "audio/mpeg", encoding: %w[-c:a libmp3lame -b:a 192k])
    }.freeze

    # A clip in the mix, after its effects. Both are counted in samples.
    Span = Data.define(:start, :length) do
      def finish = start + length
      def start_ms = Mixdown.milliseconds(start)
      def finish_ms = Mixdown.milliseconds(finish)
    end

    def self.milliseconds(samples) = (samples * 1000.0 / SAMPLE_RATE).round

    # Where each clip lies, as a list of spans per track.
    attr_reader :spans

    # Processes every clip, which takes most of the time. Works inside `directory`, which the caller removes. `loudness_lufs` is nil to keep the levels.
    def initialize(tracks:, directory:, format:, gap_ms:, loudness_lufs:, time_limit:)
      @tracks = tracks
      @directory = directory
      @format = FORMATS.fetch(format)
      @gap_ms = gap_ms
      @loudness_lufs = loudness_lufs
      @deadline = now + time_limit
      write_gap if gap_ms.positive?
      @spans = tracks.each_with_index.map { |clips, index| write_track(clips, index) }
    end

    # Each of these returns the path of a finished file, which the caller may delete.
    def mix = encode("mix", inputs, sum)

    # One track, as long as the mix, so that all tracks line up when they are placed at the same point.
    def track(index) = encode("track-#{index}", input(index), "[0:a]apad=whole_len=#{length}")

    # One clip, without the silence around it.
    def clip(index, position) = encode("clip-#{index}-#{position}", Ffmpeg.input(clip_name(index, position)), "[0:a]anull")

    def duration_ms = self.class.milliseconds(length)

    private

    attr_reader :tracks, :directory, :format, :gap_ms, :loudness_lufs, :deadline

    def length = spans.map { _1.last.finish }.max

    # Parts get the same change of volume as the mix, so they keep their balance.
    def encode(name, inputs, filters)
      output = "#{name}-finished.#{format.extension}"
      limit = (10**(PEAK_LIMIT_DB / 20.0)).round(6)
      ffmpeg(*inputs, "-filter_complex", "#{filters},volume=#{gain}dB,alimiter=limit=#{limit}:level=disabled:latency=1",
             "-map_metadata", "-1", "-ar", SAMPLE_RATE, *format.encoding, output)
      File.join(directory, output)
    end

    def gain = @gain ||= loudness_lufs ? normalizing_gain : 0

    def write_gap
      ffmpeg("-f", "lavfi", "-i", "anullsrc=r=#{SAMPLE_RATE}:cl=stereo:d=#{gap_ms / 1000.0}", "-c:a", "pcm_f32le", "gap.wav")
    end

    # A playlist instead of one FFmpeg input per clip, so long projects do not exhaust open files.
    # Returns the spans of the clips.
    def write_track(clips, index)
      names = clips.each_with_index.map { |clip, position| clip_name(index, position).tap { write_clip(clip, _1) } }
      start = 0
      spans = names.map do |name|
        Span.new(start:, length: samples_in(name)).tap { start = _1.finish + gap_ms * SAMPLE_RATE / 1000 }
      end
      names = names.flat_map { [ "gap.wav", _1 ] }.drop(1) if gap_ms.positive?
      File.write(File.join(directory, "track-#{index}.txt"), names.map { "file '#{_1}'\n" }.join)
      spans
    end

    def clip_name(index, position) = "clip-#{index}-#{position}.wav"

    # Read from the header of our own file, because a duration in milliseconds would add up to an
    # audible error over hundreds of clips. A sample is two channels of 4 bytes.
    def samples_in(name)
      header = File.binread(File.join(directory, name), 4096)
      header.byteslice(header.index("data".b) + 4, 4).unpack1("V") / 8
    end

    def write_clip(clip, name)
      # Without this, FFmpeg lowers mono audio by 3 dB when it makes it stereo.
      stereo = Probe.file(clip.path).channels == 1 ? "pan=stereo|c0=c0|c1=c0" : "aformat=channel_layouts=stereo"
      ffmpeg(*Ffmpeg.input(clip.path), "-map", "0:a:0", "-map_metadata", "-1",
             "-af", "#{Effects.filter_graph(clip.effects)},#{stereo}", "-ar", SAMPLE_RATE, "-c:a", "pcm_f32le", name)
    end

    def inputs = tracks.each_index.flat_map { input(_1) }
    def input(index) = [ "-f", "concat", *Ffmpeg.input("track-#{index}.txt") ]

    # Tracks are added together, as in any mixer, instead of being turned down to make room.
    def sum
      tracks.each_index.map { "[#{_1}:a]" }.join + "amix=inputs=#{tracks.size}:duration=longest:normalize=0"
    end

    # A plain change of volume for the whole mix, so the dynamics of the performance are kept.
    def normalizing_gain
      log = ffmpeg(*inputs, "-filter_complex", "#{sum},loudnorm=print_format=json", "-f", "null", "-")
      measured = Float(log[/"input_i" : "([^"]+)"/, 1], exception: false)
      return 0 unless measured # Silence measures as "-inf".

      (loudness_lufs - measured).clamp(-MAX_GAIN_DB, MAX_GAIN_DB).round(2)
    end

    def ffmpeg(*arguments)
      remaining = deadline - now
      raise ProcessingFailed, "Processing the audio took too long." unless remaining.positive?

      Ffmpeg.run(*arguments, chdir: directory, timeout: remaining)
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end
end
