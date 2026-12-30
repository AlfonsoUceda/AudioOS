module AudioProviders
  # A provider call that failed and should not be repeated as is.
  class Error < StandardError
    attr_reader :code

    def initialize(message, code: "provider_error")
      @code = code
      super(message)
    end
  end
end
