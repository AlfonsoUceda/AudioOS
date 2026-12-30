module AudioProcessing
  # Lowers a track while others sound. It follows where their clips lie and not how loud they are,
  # so the export and the studio's preview are equal and the volume does not pump between words.
  # frontend/src/studio/ducking.ts does the same for the preview.
  module Ducking
    # The track is fully lowered when the other sound starts, and comes back slowly after it ends.
    ATTACK_MS = 300
    RELEASE_MS = 600
    # Samples per second of the written volume: one per millisecond.
    RATE = 1_000

    # spans: [ start, finish ] pairs in milliseconds, in any order.
    # Returns the volume as [ millisecond, factor ] points, with straight lines between them.
    def self.points(spans, duck_db)
      low = 10**(-duck_db / 20.0)
      merge(spans).flat_map do |start, finish|
        [ [ start - ATTACK_MS, 1.0 ], [ start, low ], [ finish, low ], [ finish + RELEASE_MS, 1.0 ] ]
      end
    end

    # Writes the points as raw 32-bit samples, lasting at least duration_ms.
    def self.write(path, points, duration_ms)
      File.open(path, "wb") do |file|
        file.write(steady(1.0, points.first[0]))
        points.each_cons(2) do |(from, a), (to, b)|
          first = [ from, 0 ].max
          file.write(a == b ? steady(a, to - first) : (first...to).map { a + (b - a) * (_1 - from) / (to - from) }.pack("e*"))
        end
        # A little longer, because FFmpeg stops at the end of the shortest of the two.
        file.write(steady(1.0, duration_ms - points.last[0]), steady(1.0, RATE))
      end
    end

    # Joins sounds with too little between them for the volume to come back.
    def self.merge(spans)
      spans.sort.each_with_object([]) do |(start, finish), merged|
        if merged.any? && start - merged.last[1] < ATTACK_MS + RELEASE_MS
          merged.last[1] = [ merged.last[1], finish ].max
        else
          merged << [ start, finish ]
        end
      end
    end

    def self.steady(factor, count) = [ factor ].pack("e") * [ count, 0 ].max
    private_class_method :merge, :steady
  end
end
