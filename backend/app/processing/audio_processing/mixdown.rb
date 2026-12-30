module AudioProcessing
  # Mixes tracks of clips into one file, or writes its parts as separate files. All tracks start
  # together. The clips of a track follow each other, separated by a pause. Everything stays in
  # floating point until the final encoding, so no intermediate step can clip.
  class Mixdown
    # Bump when the same input starts to give different audio.
    VERSION = 1
    SAMPLE_RATE = 48_000
    # Leaves room for the peaks that lossy encoding adds.
    PEAK_LIMIT_DB = -1
    MAX_GAIN_DB = 30

    # Clips in order, and how many decibels they are lowered while tracks that are not lowered sound.
    Track = Data.define(:clips, :duck_db)
    # A source file, the normalized effects to apply to it, and the silence before it. Without
    # `pause_ms`, that is the gap, or nothing before the first clip.
    Clip = Data.define(:path, :effects, :pause_ms)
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
      @spans = tracks.each_with_index.map { |track, index| write_track(track.clips, index) }
      write_ducked_tracks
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

    # A playlist instead of one FFmpeg input per clip, so long projects do not exhaust open files.
    # Returns the spans of the clips.
    def write_track(clips, index)
      files = []
      finish = 0
      spans = clips.each_with_index.map do |clip, position|
        pause_ms = clip.pause_ms || (position.zero? ? 0 : gap_ms)
        name = clip_name(index, position).tap { write_clip(clip, _1) }
        files.push(*silence(pause_ms), name)
        Span.new(start: finish + pause_ms * SAMPLE_RATE / 1000, length: samples_in(name)).tap { finish = _1.finish }
      end
      File.write(File.join(directory, "track-#{index}.txt"), files.map { "file '#{_1}'\n" }.join)
      spans
    end

    # The files that together last pause_ms. A long pause repeats one second, to keep files small.
    def silence(pause_ms)
      seconds, rest = pause_ms.divmod(1000)
      ([ 1000 ] * seconds + [ rest ]).select(&:positive?).map do |ms|
        "silence-#{ms}.wav".tap { write_silence(ms, _1) unless File.exist?(File.join(directory, _1)) }
      end
    end

    def write_silence(ms, name)
      ffmpeg("-f", "lavfi", "-i", "anullsrc=r=#{SAMPLE_RATE}:cl=stereo:d=#{ms / 1000.0}", "-c:a", "pcm_f32le", name)
    end

    # Lowered copies replace the playlists of these tracks, in the mix and as separate files.
    def write_ducked_tracks
      @ducked = {}
      lowered, leading = tracks.each_index.partition { tracks[_1].duck_db.positive? }
      others = spans.values_at(*leading).flatten.map { [ _1.start_ms, _1.finish_ms ] }
      return if others.empty?

      lowered.each do |index|
        Ducking.write(File.join(directory, "volume.raw"), Ducking.points(others, tracks[index].duck_db), spans[index].last.finish_ms)
        ffmpeg(*input(index), "-f", "f32le", "-ar", Ducking::RATE, "-ac", 1, "-i", "volume.raw", "-filter_complex",
               "[1:a]aresample=#{SAMPLE_RATE},pan=stereo|c0=c0|c1=c0[volume];[0:a][volume]amultiply",
               "-c:a", "pcm_f32le", "-rf64", "auto", "ducked-#{index}.wav")
        @ducked[index] = "ducked-#{index}.wav"
      end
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

    def input(index)
      @ducked[index] ? Ffmpeg.input(@ducked[index]) : [ "-f", "concat", *Ffmpeg.input("track-#{index}.txt") ]
    end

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
