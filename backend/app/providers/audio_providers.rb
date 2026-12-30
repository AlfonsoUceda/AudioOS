# Entry point to speech providers. The domain knows providers only by name and capability.
module AudioProviders
  ADAPTERS = { "mock" => "AudioProviders::Mock" }.freeze

  class << self
    attr_writer :registry

    def registry
      @registry ||= Registry.new(enabled_names.to_h { |name| [ name, ADAPTERS.fetch(name).constantize.new ] })
    end

    def fetch(name) = registry.fetch(name)
    def default_name = registry.default_name

    private

    # The mock provider makes tones, not speech, so production must opt in to every provider.
    def enabled_names
      ENV.fetch("AUDIO_PROVIDERS") { Rails.env.production? ? "" : "mock" }.split(",").map(&:strip)
    end
  end
end
