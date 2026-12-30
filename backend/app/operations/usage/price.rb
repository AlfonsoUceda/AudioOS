module Usage
  # The price a person sees before approving paid work, in millionths of a US dollar.
  module Price
    # Nil if any cost is unknown.
    def self.total(costs) = (costs.sum if costs.none?(&:nil?))

    # Whether the work now costs more than the approved estimate said. An estimate that is older than
    # prices, or said that the price is unknown, promised nothing.
    def self.risen?(estimate, now)
      approved = estimate["cost_micros"]
      !approved.nil? && (now.nil? || now > approved)
    end
  end
end
