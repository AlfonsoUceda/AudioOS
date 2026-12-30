module Pronunciations
  # Adds a correction, or changes one. It is used for speech generated from then on: existing audio
  # stays as it is, as when a speaker gets another voice.
  class Save
    def self.call(workspace:, attributes:, pronunciation: workspace.pronunciations.new)
      if pronunciation.new_record? && workspace.pronunciations.count >= Pronunciation::MOST
        raise DomainError.new("too_many_pronunciations", "A workspace can have up to #{Pronunciation::MOST} pronunciations.")
      end

      pronunciation.tap { _1.update!(attributes.slice(:written, :spoken)) }
    rescue ActiveRecord::RecordNotUnique # Someone else added the same word at the same moment.
      pronunciation.errors.add(:written, :taken)
      raise ActiveRecord::RecordInvalid, pronunciation
    end
  end
end
