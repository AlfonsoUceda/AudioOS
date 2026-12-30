module Usage
  # A workspace's spending this calendar month, in UTC, and the limit its owner may have set.
  # Work in progress counts with the most it can cost, so work accepted at the same time cannot
  # pass the limit together. Amounts are millionths of a US dollar. See ADR-011.
  class Limit
    CURRENCY = "USD"
    UNRECORDED_SPEECH = <<~SQL.squish
      NOT EXISTS (SELECT 1 FROM usage_records
                  WHERE usage_records.generation_id = generations.id AND usage_records.attempt = generations.attempts)
    SQL
    UNRECORDED_PLAN = "NOT EXISTS (SELECT 1 FROM usage_records WHERE usage_records.agent_session_id = agent_sessions.id)"

    # A queued preview has not been paid for, even if an earlier attempt was.
    UNRECORDED_PREVIEW = <<~SQL.squish
      status = 'queued' OR NOT EXISTS (SELECT 1 FROM usage_records WHERE usage_records.voice_preview_id = voice_previews.id
                                       AND usage_records.attempt = voice_previews.attempts)
    SQL

    # Raises unless the workspace can pay for all of `costs`, where nil is an unknown cost. Call it in
    # the transaction that writes the new work: other requests then wait until that work counts.
    def self.check!(workspace_id:, costs:) = new(workspace_id).check!(costs)

    # For a generation about to be sent to its provider. The limit may have been lowered since it was
    # accepted, so only what is already spent or being sent counts, not everything that waits.
    def self.check_start!(generation)
      new(generation.workspace_id, generations: Generation.where(status: "processing").where.not(id: generation.id))
        .check!([ generation.max_cost_micros ])
    end

    def initialize(workspace_id, generations: Generation.where(status: %w[queued processing]))
      @workspace_id = workspace_id
      @generations = generations
    end

    # Work that costs nothing is always allowed.
    def check!(costs)
      return if costs.all? { _1 == 0 } || monthly.nil?

      # This lock does not hold up writes that only refer to the workspace.
      limit = Workspace.lock("FOR NO KEY UPDATE").find(@workspace_id).monthly_limit_micros or return
      if costs.any?(&:nil?)
        raise DomainError.new("cost_unknown", "The cost of this is not known in advance, so it cannot be used while " \
                                              "the workspace has a monthly spending limit.")
      end
      return if spent + reserved + costs.sum <= limit

      raise DomainError.new(
        "spending_limit_reached",
        "This can cost up to #{dollars(costs.sum)}, which would pass the workspace's monthly spending limit of " \
        "#{dollars(limit)}. #{dollars(spent + reserved)} is already spent or set aside for work in progress."
      )
    end

    def to_h = { limit_micros: monthly, spent_micros: spent, reserved_micros: reserved }

    private

    # Always read again: an earlier answer from the query cache may predate the lock.
    def fresh(&) = ActiveRecord::Base.uncached(&)

    def monthly = fresh { Workspace.where(id: @workspace_id).pick(:monthly_limit_micros) }

    def spent
      fresh do
        UsageRecord.where(workspace_id: @workspace_id, cost_currency: CURRENCY, created_at: Time.now.utc.beginning_of_month..)
                   .sum(:cost_micros).to_i
      end
    end

    def reserved
      fresh do
        speech = @generations.where(workspace_id: @workspace_id).where(UNRECORDED_SPEECH).sum(:max_cost_micros)
        plans = AgentSession.joins(:project).where(projects: { workspace_id: @workspace_id }, status: "planning")
                            .where(UNRECORDED_PLAN).sum(:max_cost_micros)
        previews = VoicePreview.where(workspace_id: @workspace_id, status: %w[queued processing]).where(UNRECORDED_PREVIEW)
                               .sum(:max_cost_micros)
        (speech + plans + previews).to_i
      end
    end

    # Cents, or more digits for amounts that would otherwise look like nothing.
    def dollars(micros)
      precision = micros.between?(1, 9_999) ? 6 : 2
      ActiveSupport::NumberHelper.number_to_currency(micros / 1_000_000r, precision:, strip_insignificant_zeros: precision == 6)
    end
  end
end
