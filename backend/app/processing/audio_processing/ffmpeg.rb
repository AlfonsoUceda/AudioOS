module AudioProcessing
  # Runs FFmpeg without a shell, on local files only, and stops it when it takes too long.
  module Ffmpeg
    TIMEOUT = 10.minutes

    # Returns FFmpeg's log. Relative paths are resolved from `chdir`.
    def self.run(*arguments, timeout: TIMEOUT, chdir: Dir.pwd)
      Tempfile.create("ffmpeg-log") do |log|
        pid = Process.spawn("ffmpeg", "-hide_banner", "-nostdin", "-nostats", "-y", *arguments.map(&:to_s),
                            in: File::NULL, out: File::NULL, err: log.path, chdir: chdir.to_s)
        status = wait(pid, timeout)
        output = File.read(log.path).scrub
        return output if status&.success?

        # The log can name temporary files, so it goes to our own logs and not to the user.
        Rails.event.notify("audioos.ffmpeg.failed", timed_out: status.nil?, log: output.last(2_000))
        raise ProcessingFailed, status ? "The audio could not be processed." : "Processing the audio took too long."
      end
    end

    def self.input(path) = [ "-protocol_whitelist", "file", "-i", path ]

    def self.version = @version ||= `ffmpeg -version`[/version (\S+)/, 1]

    # Returns nil if the process had to be stopped.
    def self.wait(pid, timeout)
      waiter = Process.detach(pid)
      return waiter.value if waiter.join(timeout)

      Process.kill("KILL", pid)
      waiter.join
      nil
    end
    private_class_method :wait
  end
end
