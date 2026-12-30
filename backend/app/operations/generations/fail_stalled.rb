module Generations
  # Fails generations whose worker died mid-run. They are not retried automatically, because the
  # provider may already have charged for the attempt.
  class FailStalled
    STALLED_AFTER = 15.minutes

    def self.call
      count = Generation.where(status: "processing", started_at: ...STALLED_AFTER.ago).update_all(
        status: "failed", error_code: "stalled", error_message: "The worker stopped before finishing.",
        finished_at: Time.current, updated_at: Time.current
      )
      Rails.event.notify("audioos.generation.stalled", count:) if count.positive?
      count
    end
  end
end
