# Audio processing that runs in a job and ends with an asset. It is deterministic and costs
# nothing per run, so unlike a Generation it is safe to repeat after a crash.
module BackgroundWork
  extend ActiveSupport::Concern

  STATUSES = %w[queued processing succeeded failed].freeze
  MAX_ATTEMPTS = 3
  # Must exceed the time any single run can take.
  STALLED_AFTER = 1.hour

  included do
    belongs_to :workspace
    belongs_to :asset, optional: true

    validates :status, inclusion: { in: STATUSES }
    STATUSES.each { |name| define_method(:"#{name}?") { status == name } }
  end

  class_methods do
    # Moves queued -> processing once, so a duplicate job does nothing. Returns nil if there is nothing to do.
    def claim(id)
      claimed = where(id:, status: "queued").update_all(
        [ "status = 'processing', attempts = attempts + 1, started_at = :now, updated_at = :now", { now: Time.current } ]
      )
      find(id) if claimed.positive?
    end

    # Finds the record for this work, or makes and queues it. Call it inside a transaction.
    # Returns [ record, created ].
    def obtain(**key, &)
      attempts ||= 0
      record = create_or_find_by!(**key, &)
      created = record.previously_new_record?
      created ? record.enqueue : record.reuse
      [ record, created ]
    rescue ActiveRecord::RecordNotFound # Assets::Cleanup deleted it in between.
      (attempts += 1) < 3 ? retry : raise
    end

    # Repeats whatever was left behind by a worker that died.
    def recover_stalled
      where(status: "processing", started_at: ...STALLED_AFTER.ago).find_each do |work|
        if work.attempts < MAX_ATTEMPTS
          work.while_owned { work.enqueue }
        else
          work.fail_with("stalled", "Processing stopped before finishing.")
        end
      end
    end
  end

  # Queues the record together with its job, in the caller's transaction.
  def enqueue
    update!(status: "queued", error_code: nil, error_message: nil, finished_at: nil)
    self.class::JOB.constantize.perform_later(id)
  end

  # Asking for work again renews its age, so Assets::Cleanup leaves it alone.
  def reuse
    touch
    retry_if_failed
  end

  # Does nothing unless the record failed and nobody else retried it first.
  def retry_if_failed
    with_lock do
      next unless failed?

      self.attempts = 0
      enqueue
    end
  end

  # Yields only if this attempt still owns the record.
  def while_owned
    transaction do
      attempt = attempts
      reload.lock!
      next false unless processing? && attempts == attempt

      yield
      true
    end
  end

  def fail_with(code, message)
    while_owned do
      update!(status: "failed", error_code: code, error_message: message, finished_at: Time.current)
      announce
    end
  end

  # Tells other applications that the work ended. Call it in the transaction that ends it.
  def announce = nil
end
