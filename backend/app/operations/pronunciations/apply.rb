module Pronunciations
  # Returns the text as a voice should get it. Only whole words are replaced, and capitals count, so
  # that SEAT the brand is not every seat. The longest entry wins, and nothing is replaced twice.
  # frontend/src/studio/pronunciation.ts finds the same words.
  class Apply
    def self.call(workspace, text)
      entries = workspace.pronunciations.pluck(:written, :spoken).to_h
      return text if entries.empty?

      words = Regexp.union(entries.keys.sort_by { -_1.length })
      text.gsub(/(?<![\p{L}\p{M}\p{N}])#{words}(?![\p{L}\p{M}\p{N}])/) { entries.fetch(_1) }
    end
  end
end
