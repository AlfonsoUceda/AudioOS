module AudioProviders
  # language is a BCP 47 tag, or nil when the voice is not tied to one.
  Voice = Data.define(:id, :name, :language) do
    def initialize(language: nil, **) = super
  end
end
