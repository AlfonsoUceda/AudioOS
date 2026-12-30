module AudioProviders
  # The result of a speech generation. cost_micros is millionths of cost_currency, nil if unknown.
  Speech = Data.define(:audio, :mime_type, :extension, :request_id, :model_version,
                       :cost_micros, :cost_currency, :licensing)
end
