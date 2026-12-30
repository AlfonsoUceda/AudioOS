module AudioProviders
  # What one model can do. options maps an option name to its default and allowed range.
  ModelSpec = Data.define(:id, :operations, :max_characters, :options)
end
