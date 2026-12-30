module AudioProviders
  class Registry
    # providers: { name => adapter }. The first one is the default.
    def initialize(providers)
      @providers = providers
    end

    def fetch(name)
      @providers[name] || raise(DomainError.new("unknown_provider", "Provider '#{name}' is not available."))
    end

    def default_name
      @providers.keys.first || raise(DomainError.new("unknown_provider", "No speech provider is configured."))
    end

    def each(&) = @providers.each(&)
  end
end
