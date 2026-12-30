module Renders
  # Writes the parts of a project as separate files into a ZIP, for work in another editor.
  class Package
    MAX_NAME = 60
    SPOKEN_NAME = 30

    attr_reader :path

    def initialize(mixdown:, arrangement:, times:, path:)
      @mixdown = mixdown
      @arrangement = arrangement
      @times = times
      @path = path
    end

    # files: "tracks" or "segments". Returns a description of the audio inside, which has the same
    # encoding in every file. Its duration is that of the whole project.
    def write(files)
      Zip::OutputStream.open(path) do |zip|
        arrangement.tracks.each_with_index do |items, index|
          name = file_name(number(index, arrangement.tracks), items.first.track_name)
          files == "tracks" ? add_track(zip, name, items, index) : add_segments(zip, name, items, index)
        end
      end
      @info.with(duration_ms: mixdown.duration_ms)
    end

    private

    attr_reader :mixdown, :arrangement, :times

    def add_track(zip, name, items, index)
      add_audio(zip, name, mixdown.track(index))
      spoken = items.select(&:spoken)
      return if spoken.empty?

      Subtitles::MIME_TYPES.each_key do |format|
        start_entry(zip, "#{name}.#{format}")
        zip.write(Subtitles.new(spoken, times).public_send(format))
      end
    end

    def add_segments(zip, folder, items, index)
      items.each_with_index do |item, position|
        name = file_name(number(position, items), item.text.squish.truncate(SPOKEN_NAME, separator: " ", omission: ""))
        add_audio(zip, "#{folder}/#{name}", mixdown.clip(index, position))
      end
    end

    # Deletes each file once it is packed, so the parts never fill the disk together.
    def add_audio(zip, name, file)
      @info ||= AudioProcessing::Probe.file(file)
      start_entry(zip, name + File.extname(file))
      File.open(file, "rb") { IO.copy_stream(_1, zip) }
      File.delete(file)
    end

    # The fastest compression is enough, because it is there for the silence between segments.
    def start_entry(zip, name) = zip.put_next_entry(name, nil, nil, Zip::Entry::DEFLATED, Zlib::BEST_SPEED)

    # Numbers keep the files in order in any file browser.
    def number(index, list) = (index + 1).to_s.rjust([ list.size.to_s.size, 2 ].max, "0")

    # Leaves out what Windows, macOS or a ZIP path cannot have in a name.
    def file_name(number, text)
      text = text.unicode_normalize(:nfc).gsub(%r{[/\\:*?"<>|[:cntrl:]]}, " ").squish
      [ number, text.first(MAX_NAME).gsub(/[. ]+\z/, "").presence ].compact.join(" ")
    end
  end
end
