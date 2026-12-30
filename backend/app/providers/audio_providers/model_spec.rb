module AudioProviders
  # What one model can do. options maps an option name to its default and allowed range.
  # max_bytes is for providers that limit the size of the UTF-8 text.
  ModelSpec = Data.define(:id, :operations, :max_characters, :max_bytes, :options) do
    def initialize(max_bytes: nil, **) = super
  end
end
