module AgentPlanners
  class Rules
    # Reads one instruction against one project. Clauses are matched whole, never by keyword, so
    # "remove the echo from segment 2" cannot be mistaken for "remove segment 2".
    class Interpreter
      # Ends planning with a message for the person.
      Unclear = Class.new(StandardError)

      EXAMPLES = <<~TEXT.strip.freeze
        I follow a fixed set of requests for now. For example:
        - Change segment 2 to "Bring a hat."
        - Replace "Sunday" with "Monday"
        - Give segment 3 to Ana
        - Use the bass voice for Ana
        - Add "See you there." as Ana
        - Remove segment 4
        - Generate the changed segments
        - Regenerate segment 2 at speed 1.2
        - Compare revisions 3 and 5
        - Go back to revision 3
      TEXT

      QUOTE = /"([^"]+)"|“([^”]+)”|«([^»]+)»/
      VERB = /(?:please )?(?:add|assign|change|compare|delete|generate|give|go|make|regenerate|remove|replace|restore|set|use)\b/i
      SEPARATOR = /\s*(?:[;\n]+|[.!?]+(?=\s|\z)|,?\s+(?:and\s+)?then\s+|,?\s+and\s+(?=#{VERB})|,\s*(?=#{VERB}))\s*/i

      Q = "⟦(?<%s>\\d+)⟧".freeze
      NUMBERS = '\d+(?:(?:,\s*and\s+|,\s*|\s+and\s+)\d+)*'.freeze
      TARGET = "(?:(?:segments?|lines?)\\s+(?<numbers>#{NUMBERS})|" \
               "(?<pronoun>it|them|this|(?:this|the selected)\\s+(?:segment|line|sentence)))".freeze
      CHANGED = "(?:(?:the\\s+)?(?:changed|outdated|missing)\\s+(?:segments?|lines?|audio)|" \
                "(?:the\\s+)?(?:segments?|lines?)\\s+(?:whose\\s+text|that)\\s+(?:has\\s+|have\\s+)?changed|" \
                "what\\s+(?:has\\s+)?changed)".freeze

      def initialize(context)
        @context = context
        @segments = context[:tracks].flat_map { |track| track[:segments].map(&:dup) }
        @steps = []
        @touched = []
      end

      def plan(instruction)
        clauses = split(instruction)
        clauses.each do |clause|
          @clause = clause
          next if read_clause

          raise Unclear, "I did not understand “#{unquote(clause)}”, so I planned nothing.\n\n#{EXAMPLES}"
        end
        raise Unclear, EXAMPLES if clauses.empty?
        if clauses.many? && @steps.any? { _1[:tool].in?(%w[restore_revision compare_revisions]) }
          raise Unclear, "Restore or compare revisions on their own, then ask for the rest."
        end

        Plan.new(steps: @steps)
      rescue Unclear => message
        Plan.new(reply: message.message)
      end

      private

      # Quoted text is set aside first, so its words and punctuation are never read as a request.
      def split(instruction)
        @quotes = []
        text = instruction.delete("⟦⟧").gsub(QUOTE) do
          @quotes << Regexp.last_match.captures.compact.first
          "⟦#{@quotes.size - 1}⟧"
        end
        text.split(SEPARATOR).map { _1.squish.sub(/\A(?:please|can you|could you)\s+/i, "").sub(/,?\s+please\z/i, "") }
            .compact_blank
      end

      def read_clause
        change_text || replace_text || change_speaker || change_voice || add || remove || generate || restore || compare
      end

      def change_text
        match = on("(?:change|set|make)\\s+(?:the\\s+text\\s+of\\s+)?#{TARGET}\\s+(?:to\\s+say|to|say)\\s+#{Q % :text}") || return
        targets(match).each { |segment| write(segment, quote(match[:text])) }
      end

      def replace_text
        match = on("(?:replace|change)\\s+#{Q % :old}\\s+(?:with|to|by)\\s+#{Q % :new}(?:\\s+in\\s+#{TARGET}|\\s+everywhere)?") || return
        old = quote(match[:old])
        found = (match[:numbers] || match[:pronoun] ? targets(match) : kept).select { _1[:text].include?(old) }
        raise Unclear, "“#{old}” does not appear there. Capital letters count." if found.empty?

        @touched = found
        found.each { |segment| write(segment, segment[:text].gsub(old) { quote(match[:new]) }) }
      end

      def change_speaker
        match = on("(?:use|assign)\\s+#{speaker}\\s+(?:for|to|on)\\s+#{TARGET}") ||
          on("give\\s+#{TARGET}\\s+to\\s+#{speaker}") ||
          on("(?:change|set)\\s+the\\s+speaker\\s+of\\s+#{TARGET}\\s+to\\s+#{speaker}") || return
        chosen = named(@context[:speakers], match[:speaker])
        targets(match).each do |segment|
          segment.merge!(speaker_id: chosen[:id], audio_status: "stale", edited: true)
          step("change_segment_speaker", segment_id: segment[:id], speaker_id: chosen[:id])
        end
      end

      def change_voice
        match = on("(?:use|set)\\s+(?:the\\s+)?#{voice}(?:\\s+voice)?\\s+for\\s+#{speaker}") ||
          on("(?:change|set)\\s+#{speaker}['’]s?\\s+voice\\s+to\\s+(?:the\\s+)?#{voice}") || return
        chosen = @context[:voices].find { |item| [ item[:id], item[:name] ].any? { same?(_1, match[:voice]) } }
        @touched = []
        step("change_speaker_voice", speaker_id: named(@context[:speakers], match[:speaker])[:id],
             provider: chosen[:provider], voice_id: chosen[:id])
      end

      def add
        match = on("add\\s+(?:(?:a\\s+)?(?:segment|line)\\s+(?:saying\\s+)?)?#{Q % :text}(?:\\s+(?:as|by|for|with)\\s+#{speaker})?" \
                   "(?:\\s+(?:to|on)\\s+(?:the\\s+)?(?:track\\s+)?#{track}(?:\\s+track)?)?") || return
        raise Unclear, "Add a track first." if @context[:tracks].empty?
        raise Unclear, "Say which track to add it to." if match[:track].nil? && @context[:tracks].many?

        chosen = match[:track] ? named(@context[:tracks], match[:track]) : @context[:tracks].first
        speaker_id = match[:speaker] && named(@context[:speakers], match[:speaker])[:id]
        @touched = nil
        step("add_segment", **{ track_id: chosen[:id], text: quote(match[:text]), speaker_id: }.compact)
      end

      def remove
        match = on("(?:remove|delete)\\s+#{TARGET}") || return
        targets(match).each do |segment|
          segment[:removed] = true
          step("remove_segment", segment_id: segment[:id])
        end
      end

      def generate
        match = on("(?:re)?generate\\s+(?:only\\s+|just\\s+)?(?:(?:the\\s+)?(?:audio|speech)\\s+(?:for|of)\\s+)?" \
                   "(?:#{TARGET}|(?<changed>#{CHANGED})|(?<all>everything|all(?:\\s+(?:the\\s+)?(?:segments|lines))?)|" \
                   "#{speaker}['’]s?\\s+(?:segments?|lines?))(?:\\s+(?:at|with)\\s+(?:a\\s+)?speed\\s+(?:of\\s+)?(?<speed>\\d+(?:\\.\\d+)?)x?)?") || return
        chosen = to_generate(match)
        raise Unclear, "There is nothing to generate: that audio is up to date." if chosen.empty?

        chosen.each { |segment| step("generate_speech", **{ segment_id: segment[:id], speed: match[:speed]&.to_f }.compact) }
      end

      def to_generate(match)
        if match[:changed] then kept.select { needs_audio?(_1) }
        elsif match[:all] then kept.select { _1[:speaker_id] }
        elsif match[:speaker]
          owner = named(@context[:speakers], match[:speaker])
          kept.select { _1[:speaker_id] == owner[:id] }
              .presence || raise(Unclear, "#{owner[:name]} has no segments in this project.")
        else targets(match)
        end
      end

      def needs_audio?(segment)
        segment[:speaker_id] && segment[:audio_status] != "current" && (!segment[:generating] || segment[:edited])
      end

      def restore
        match = on('(?:restore|go\s+back\s+to)\s+(?:revision|version)\s+(?<number>\d+)') || return
        step("restore_revision", number: revision(match[:number]))
      end

      def compare
        match = on('compare\s+(?:(?:revisions?|versions?)\s+)?(?<from>\d+)\s+(?:and|with|to)\s+(?:(?:revision|version)\s+)?(?<to>\d+)') ||
          on('compare\s+(?:with|to)\s+(?:revision|version)\s+(?<from>\d+)') || return
        to = match.names.include?("to") ? revision(match[:to]) : @context[:project][:revision]
        step("compare_revisions", from: revision(match[:from]), to:)
      end

      def on(pattern) = @clause.match(/\A#{pattern}\z/i)
      def speaker = names(:speaker, @context[:speakers].pluck(:name))
      def track = names(:track, @context[:tracks].pluck(:name))
      def voice = names(:voice, @context[:voices].flat_map { [ _1[:id], _1[:name] ] })

      # Longest first, so "Ana María" wins over "Ana". Matches nothing when there are no names.
      def names(group, list)
        "(?<#{group}>#{list.any? ? list.sort_by { -_1.length }.map { Regexp.escape(_1) }.join('|') : '(?!)'})"
      end

      def named(list, name) = list.find { same?(_1[:name], name) }
      def same?(one, other) = one.casecmp?(other)

      # The segments a clause names. They become what "it" means in the next one.
      def targets(match)
        return @touched = numbered(match[:numbers].scan(/\d+/).map(&:to_i).uniq) if match[:numbers]

        focus = kept.select { _1[:id] == @context[:focus_segment_id] }
        if match[:pronoun].match?(/\A(?:it|them)\z/i)
          raise Unclear, "Apply the new segment first, then ask for its audio." if @touched.nil?

          found = @touched.presence || focus
        else
          found = focus.presence || @touched.to_a
        end
        @touched = found.reject { _1[:removed] }.presence ||
          raise(Unclear, "Say which segment you mean by its number, or choose it first.")
      end

      def numbered(numbers)
        numbers.map do |number|
          kept.find { _1[:number] == number } || raise(Unclear, "There is no segment #{number}.")
        end
      end

      def revision(number)
        return number.to_i if number.to_i.between?(1, @context[:project][:revision])

        raise Unclear, "There is no revision #{number}."
      end

      def write(segment, text)
        segment.merge!(text:, audio_status: "stale", edited: true)
        step("update_segment_text", segment_id: segment[:id], text:)
      end

      def kept = @segments.reject { _1[:removed] }
      def step(tool, **arguments) = @steps << { tool:, arguments: }
      def quote(index) = @quotes.fetch(index.to_i)
      def unquote(clause) = clause.gsub(/⟦(\d+)⟧/) { "\"#{quote(Regexp.last_match(1))}\"" }
    end
  end
end
