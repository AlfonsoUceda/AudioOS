module AgentTools
  class GenerateSpeech < Base
    def description = "Generate new audio for one segment. May cost money. Earlier takes are kept."

    def parameters
      { segment_id: { type: "string", description: "Segment ID" },
        speed: { type: "number", description: "Speaking speed, if the model supports it. 1 is normal", optional: true } }
    end

    def summary(run, args)
      "Generate audio for #{run.label(args[:segment_id])}#{" at speed #{args[:speed]}" if args[:speed]}"
    end

    def call(run, args)
      options = args.key?(:speed) ? { "speed" => args[:speed] } : {}
      run.generate(run.segment(args[:segment_id]), options)
    end
  end
end
