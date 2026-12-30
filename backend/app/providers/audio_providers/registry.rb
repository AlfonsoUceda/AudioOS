module AudioProviders
  class Registry
    # providers: { name => adapter }, in order of preference.
    def initialize(providers)
      @providers = providers
    end

    def fetch(name)
      @providers[name] || raise(DomainError.new("unknown_provider", "Provider '#{name}' is not available."))
    end

    def names = @providers.keys
    def each(&) = @providers.each(&)
  end
end
