module Renders
  # Checks export settings and fills in defaults, so stored settings are complete.
  class Settings
    GAP_MS = 0..10_000
    LOUDNESS_LUFS = -31..-9
    # One mixed file, or a ZIP with a file per track or per segment.
    FILES = %w[mix tracks segments].freeze
    DEFAULTS = { files: "mix", format: "wav", gap_ms: 250, loudness_lufs: nil }.freeze

    # settings: files, format, gap_ms and loudness_lufs, all optional. Other keys are left out.
    def self.call(settings)
      settings = DEFAULTS.merge(settings.to_h.symbolize_keys.slice(*DEFAULTS.keys))
      unless AudioProcessing::Mixdown::FORMATS.key?(settings[:format])
        refuse("The format must be one of: #{AudioProcessing::Mixdown::FORMATS.keys.join(', ')}.")
      end
      refuse("'files' must be one of: #{FILES.join(', ')}.") unless FILES.include?(settings[:files])
      check_range(settings, :gap_ms, GAP_MS)
      check_range(settings, :loudness_lufs, LOUDNESS_LUFS) unless settings[:loudness_lufs].nil?
      settings
    end

    def self.check_range(settings, name, range)
      return if settings[name].is_a?(Integer) && range.cover?(settings[name])

      refuse("'#{name}' must be a whole number from #{range.min} to #{range.max}.")
    end

    def self.refuse(message) = raise(DomainError.new("invalid_settings", message))
    private_class_method :check_range, :refuse
  end
end
