module Usage
  # Totals a workspace's usage per project, provider, model and currency. Dates are inclusive, in UTC.
  # Characters are nil for the agent's language model,
  # and the project for previews of voices. Calls without a known cost form their own rows,
  # so a total never hides them.
  class Report
    KEYS = %i[project_id provider model cost_currency].freeze
    Row = Data.define(:project_id, :project_name, :provider, :model, :calls, :characters, :cost_micros, :cost_currency)

    def self.call(workspace:, from:, to:)
      if from > to
        raise DomainError.new("invalid_request", "The start date must not be after the end date.", status: :bad_request)
      end

      period = from.in_time_zone("UTC")...(to + 1).in_time_zone("UTC")
      totals = workspace.usage_records.where(created_at: period).group(*KEYS)
                        .pluck(*KEYS, Arel.sql("COUNT(*)"), Arel.sql("SUM(characters)"), Arel.sql("SUM(cost_micros)"))
      names = workspace.projects.where(id: totals.map(&:first)).pluck(:id, :name).to_h
      rows = totals.map do |project_id, provider, model, cost_currency, calls, characters, cost|
        Row.new(project_id:, project_name: names[project_id], provider:, model:, calls:, characters:,
                cost_micros: cost&.to_i, cost_currency:)
      end
      rows.sort_by { |row| [ row.project_name.to_s, row.project_id.to_s, row.provider, row.model, row.cost_currency.to_s ] }
    end
  end
end
