module Renders
  # Turns what a render says into subtitles. The time of each segment is exact. A long segment is
  # divided into several subtitles, and their times inside it are estimated from their length.
  class Subtitles
    MIME_TYPES = { "srt" => "application/x-subrip", "vtt" => "text/vtt" }.freeze
    # The usual limits for reading on a screen.
    LINE_LENGTH = 42
    LINES = 2

    Cue = Data.define(:start_ms, :end_ms, :lines)

    # track_id: only the subtitles of this track.
    def self.call(render, format:, track_id: nil)
      if render.segment_times.blank?
        raise DomainError.new("subtitles_unavailable", "This export has no subtitles. It may be unfinished, from before AudioOS had subtitles, or without speech.")
      end

      items = Arrangement.new(render.project_revision).items.select(&:spoken)
      items = items.select { _1.track_id == track_id } if track_id
      raise DomainError.new("track_not_found", "The export has no speech on such a track.") if items.empty?

      new(items, render.segment_times).public_send(MIME_TYPES.key?(format) ? format : raise(ArgumentError, format))
    end

    # times maps the id of each segment to its start and end in milliseconds.
    def initialize(items, times)
      @cues = items.flat_map { |item| cues(item.text, *times.fetch(item.segment_id)) }.sort_by.with_index { |cue, index| [ cue.start_ms, index ] }
    end

    def srt
      @cues.each.with_index(1).map { |cue, number| "#{number}\n#{period(cue, ',')}\n#{cue.lines.join("\n")}\n" }.join("\n")
    end

    def vtt
      [ "WEBVTT\n", *@cues.map { |cue| "#{period(cue, '.')}\n#{cue.lines.map { escape(_1) }.join("\n")}\n" } ].join("\n")
    end

    private

    def cues(text, start_ms, end_ms)
      blocks = sentences(text).flat_map { wrap(_1).each_slice(LINES).to_a }
      weights = blocks.map { _1.sum(&:length) }
      ends = weights.each_with_object([]) { |weight, sums| sums << weight + sums.last.to_i }
                    .map { start_ms + (end_ms - start_ms) * _1 / weights.sum }
      blocks.zip([ start_ms, *ends ], ends).map { |lines, from, to| Cue.new(start_ms: from, end_ms: to, lines:) }
    end

    # Joins short sentences while they fit in one subtitle, so none passes too quickly to read.
    def sentences(text)
      text.squish.split(/(?<=[.!?…])\s+|(?<=[。！？])/).each_with_object([]) do |sentence, parts|
        joined = [ parts.last, sentence ].compact.join(" ")
        parts.any? && wrap(joined).size <= LINES ? parts[-1] = joined : parts << sentence
      end
    end

    # Uses the narrowest width that needs no more lines, so the last line is not a single word.
    def wrap(text)
      fewest = wrap_at(text, LINE_LENGTH)
      narrowest = (text.length / fewest.size.to_f).ceil
      (narrowest...LINE_LENGTH).each { |width| wrap_at(text, width).then { return _1 if _1.size == fewest.size } }
      fewest
    end

    # Breaks inside a word only if it is longer than a line, as in scripts without spaces.
    def wrap_at(text, width)
      words = text.split.flat_map { |word| word.length > LINE_LENGTH ? word.scan(/.{1,#{width}}/) : word }
      words.each_with_object([]) do |word, lines|
        fits = lines.any? && lines.last.length + 1 + word.length <= width
        fits ? lines[-1] = "#{lines.last} #{word}" : lines << word
      end
    end

    def period(cue, separator) = [ cue.start_ms, cue.end_ms ].map { timestamp(_1, separator) }.join(" --> ")

    def timestamp(milliseconds, separator)
      seconds, milliseconds = milliseconds.divmod(1000)
      format("%02d:%02d:%02d%s%03d", seconds / 3600, seconds / 60 % 60, seconds % 60, separator, milliseconds)
    end

    def escape(text) = text.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
  end
end
