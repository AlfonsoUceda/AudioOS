module Generations
  # Fails generations whose worker died mid-run. They are not retried automatically, because the
  # provider may already have charged for the attempt.
  class FailStalled
    STALLED_AFTER = 15.minutes

    def self.call
      count = Generation.where(status: "processing", started_at: ...STALLED_AFTER.ago).find_each.count { fail_if_stalled(_1) }
      Rails.event.notify("audioos.generation.stalled", count:) if count.positive?
      count
    end

    # It may have finished, or started again, while this waited for the lock.
    def self.fail_if_stalled(generation)
      generation.with_lock do
        next false unless generation.processing? && generation.started_at < STALLED_AFTER.ago

        generation.update!(status: "failed", error_code: "stalled", error_message: "The worker stopped before finishing.",
                           finished_at: Time.current)
        Webhooks::Publish.generation(generation)
        true
      end
    end
    private_class_method :fail_if_stalled
  end
end
