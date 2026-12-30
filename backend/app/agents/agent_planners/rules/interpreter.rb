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
        - Move segment 3 before segment 1
        - Add a subtle radio effect to segment 2 (or to the track Voice)
        - Make segment 2 louder (or quieter, faster, slower, deeper, higher)
        - Generate the changed segments
        - Regenerate segment 2 at speed 1.2
        - Compare revisions 3 and 5
        - Go back to revision 3
        - Export as MP3
      TEXT

      QUOTE = /"([^"]+)"|“([^”]+)”|«([^»]+)»/
      VERB = /(?:please )?(?:add|assign|change|compare|delete|export|generate|give|go|make|move|regenerate|remove|rename|replace|restore|set|use)\b/i
      SEPARATOR = /\s*(?:[;\n]+|[.!?]+(?=\s|\z)|,?\s+(?:and\s+)?then\s+|,?\s+and\s+(?=#{VERB})|,\s*(?=#{VERB}))\s*/i

      Q = "⟦(?<%s>\\d+)⟧".freeze
      NUMBERS = '\d+(?:(?:,\s*and\s+|,\s*|\s+and\s+)\d+)*'.freeze
      TARGET = "(?:(?:segments?|lines?)\\s+(?<numbers>#{NUMBERS})|" \
               "(?<pronoun>it|them|this|(?:this|the selected)\\s+(?:segment|line|sentence)))".freeze
      CHANGED = "(?:(?:the\\s+)?(?:changed|outdated|missing)\\s+(?:segments?|lines?|audio)|" \
                "(?:the\\s+)?(?:segments?|lines?)\\s+(?:whose\\s+text|that)\\s+(?:has\\s+|have\\s+)?changed|" \
                "what\\s+(?:has\\s+)?changed)".freeze

      # Wording that sets one parameter of an effect: relative to its present value, or absolute.
      NUDGES = {
        "louder" => [ "gain", "db", 3 ], "quieter" => [ "gain", "db", -3 ],
        "faster" => [ "speed", "factor", 0.1 ], "slower" => [ "speed", "factor", -0.1 ],
        "higher" => [ "pitch", "semitones", 2 ], "deeper" => [ "pitch", "semitones", -2 ]
      }.freeze
      NEUTRAL = { "gain" => 0, "speed" => 1, "pitch" => 0 }.freeze
      RADIO_AMOUNTS = { "subtle" => 25, "strong" => 85 }.freeze

      def initialize(context)
        @context = context
        @tracks = context[:tracks].map(&:dup)
        @segments = @tracks.flat_map { |track| track[:segments].map { _1.merge(track_id: track[:id]) } }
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
        if clauses.many? && @steps.any? { _1[:tool].in?(%w[restore_revision compare_revisions export_project]) }
          raise Unclear, "Ask for restoring, comparing or exporting on its own, without other changes."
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
        change_text || replace_text || change_speaker || change_voice || add || remove || move || rename_track ||
          remove_track || nudge || add_effect || remove_effect || generate || restore || compare || export
      end

      def change_text
        match = on("(?:change|set|make)\\s+(?:the\\s+text\\s+of\\s+)?#{TARGET}\\s+(?:to\\s+say|to|say)\\s+#{Q % :text}") || return
        targets(match).each { |segment| write(segment, quote(match[:text])) }
      end

      def replace_text
        match = on("(?:replace|change)\\s+#{Q % :old}\\s+(?:with|to|by)\\s+#{Q % :new}(?:\\s+in\\s+#{TARGET}|\\s+everywhere)?") || return
        old = quote(match[:old])
        found = (match[:numbers] || match[:pronoun] ? targets(match) : kept.reject { _1[:kind] == "audio" }).select { _1[:text].include?(old) }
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
        @touched = "Apply the new segment first, then ask for its audio."
        step("add_segment", **{ track_id: chosen[:id], text: quote(match[:text]), speaker_id: }.compact)
      end

      def remove
        match = on("(?:remove|delete)\\s+#{TARGET}") || return
        targets(match).each do |segment|
          segment[:removed] = true
          step("remove_segment", segment_id: segment[:id])
        end
      end

      def move
        match = on("move\\s+#{TARGET}\\s+(?:to\\s+(?:position\\s+(?<position>\\d+)|the\\s+(?<edge>start|beginning|end)|" \
                   "(?:the\\s+)?(?:track\\s+)?#{track}(?:\\s+track)?)|(?<side>before|after)\\s+(?:segment|line)\\s+(?<anchor>\\d+))") || return
        moving = targets(match)
        raise Unclear, "Move one segment at a time." if moving.many?

        segment = moving.first
        track_id, position = destination(segment, match)
        relocate(segment, track_id, position)
        step("move_segment", **{ segment_id: segment[:id], position:, track_id: }.reject { |key, value|
          key == :track_id && value == segment[:track_id_before]
        })
      end

      # [ track ID, position ]
      def destination(segment, match)
        if match[:anchor]
          anchor = numbered([ match[:anchor].to_i ]).first
          raise Unclear, "A segment cannot be moved next to itself." if anchor.equal?(segment)

          index = others(anchor[:track_id], segment).index { _1.equal?(anchor) }
          [ anchor[:track_id], index + (match[:side].casecmp?("before") ? 1 : 2) ]
        elsif match[:track]
          id = named(@context[:tracks], match[:track])[:id]
          [ id, others(id, segment).size + 1 ]
        else
          size = others(segment[:track_id], segment).size + 1
          wanted = match[:position]&.to_i || (match[:edge].casecmp?("end") ? size : 1)
          raise Unclear, "That track has #{size} segments." unless wanted.between?(1, size)

          [ segment[:track_id], wanted ]
        end
      end

      def others(track_id, segment) = kept.select { _1[:track_id] == track_id && !_1.equal?(segment) }

      # Keeps the order current, so a later clause can count on it.
      def relocate(segment, track_id, position)
        neighbour = others(track_id, segment)[position - 1]
        segment.merge!(track_id_before: segment[:track_id], track_id:)
        @segments.delete_if { _1.equal?(segment) }
        @segments.insert(neighbour ? @segments.index { _1.equal?(neighbour) } : @segments.size, segment)
      end

      def rename_track
        match = on("rename\\s+(?:the\\s+)?(?:track\\s+)?#{track}(?:\\s+track)?\\s+to\\s+#{Q % :name}") || return
        step("rename_track", track_id: named(@context[:tracks], match[:track])[:id], name: quote(match[:name]))
      end

      def remove_track
        match = on("(?:remove|delete)\\s+(?:the\\s+)?(?:track\\s+#{track}|#{track}\\s+track)") || return
        id = named(@context[:tracks], match[:track])[:id]
        @segments.each { _1[:removed] = true if _1[:track_id] == id }
        step("remove_track", track_id: id)
      end

      def nudge
        match = on("make\\s+#{place}\\s+(?:sound\\s+)?(?:a\\s+(?:bit|little)\\s+)?(?<nudge>#{NUDGES.keys.join('|')})") || return
        type, param, change = NUDGES.fetch(match[:nudge].downcase)
        limits = effect_limits(type, param)
        places(match).each do |place|
          present = effect_on(place, type)&.dig("params", param) || NEUTRAL.fetch(type)
          apply(place, type, param => (present + change).round(2).clamp(limits[:min], limits[:max]))
        end
      end

      def add_effect
        match = on("(?:add|apply)\\s+(?:an?\\s+|the\\s+)?(?:(?<strength>#{RADIO_AMOUNTS.keys.join('|')})\\s+)?#{effect}" \
                   "(?:\\s+effect)?\\s+to\\s+#{place}") || return
        type = effect_type(match)
        raise Unclear, "Set the equalizer in the studio, where you can choose each band." if type == "equalizer"
        raise Unclear, "Trim audio in the studio, where you can choose which part to keep." if type == "trim"
        raise Unclear, "Only the radio effect can be subtle or strong." if match[:strength] && type != "radio"

        params = match[:strength] ? { "amount" => RADIO_AMOUNTS.fetch(match[:strength].downcase) } : {}
        places(match).each { |place| apply(place, type, params) }
      end

      def remove_effect
        match = on("(?:remove|delete)\\s+(?:the\\s+)?(?:(?<every>(?:all\\s+)?(?:the\\s+)?effects)|#{effect}(?:\\s+effect)?)" \
                   "\\s+(?:from|on)\\s+#{place}") || return
        found = places(match).flat_map do |place|
          types = place[:effects].pluck("type")
          types &= [ effect_type(match) ] unless match[:every]
          place[:effects] = place[:effects].reject { _1["type"].in?(types) }
          types.each { |type| effect_step("remove", place, effect: type) }
        end
        raise Unclear, "There is no such effect to remove there." if found.empty?

        found
      end

      def apply(place, type, params)
        place[:effects] = place[:effects].reject { _1["type"] == type } + [ { "type" => type, "params" => params } ]
        effect_step("apply", place, effect: type, params:)
      end

      def effect_step(verb, place, **arguments)
        return step("#{verb}_track_effect", track_id: place[:id], **arguments) if @tracks.include?(place)

        step("#{verb}_effect", segment_id: place[:id], **arguments)
      end

      # Where effects can go: segments, or a track by its name.
      def place = "(?:#{TARGET}|(?:the\\s+)?(?:whole\\s+)?(?:track\\s+#{track}|#{track}\\s+track))"

      def places(match)
        return targets(match) unless match[:track]

        @touched = "Name the track again instead of saying “it”."
        [ named(@tracks, match[:track]) ]
      end

      def effect_on(place, type) = place[:effects].find { _1["type"] == type }
      def effect_limits(type, param) = @context[:effects].find { _1[:type] == type }[:params].fetch(param)
      def effect_type(match) = match[:effect].downcase.squish.tr(" ", "_")
      def effect = names(:effect, @context[:effects].map { _1[:type].tr("_", " ") })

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

      def export
        match = on('export(?:\s+(?:the\s+project|it|everything))?\s+(?:as|to)\s+(?:an?\s+)?(?<format>wav|flac|mp3)(?:\s+file)?') || return
        step("export_project", format: match[:format].downcase)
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
          raise Unclear, @touched if @touched.is_a?(String)

          found = @touched.presence || focus
        else
          found = focus.presence || Array.wrap(@touched).grep(Hash)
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
