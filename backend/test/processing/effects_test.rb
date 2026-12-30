require "test_helper"

class AudioProcessingEffectsTest < ActiveSupport::TestCase
  test "FFmpeg accepts every effect at its lowest, default and highest values" do
    AudioProcessing::Effects::ALL.each_value do |effect|
      [ ->(rule) { rule.range.min }, ->(rule) { rule.default }, ->(rule) { rule.range.max } ].each do |choose|
        chain = [ { "type" => effect.type, "params" => effect.parameters.transform_values { choose.(_1).to_f } } ]
        graph = AudioProcessing::Effects.filter_graph(chain)
        AudioProcessing::Ffmpeg.run("-f", "lavfi", "-i", "sine=d=0.3:r=24000", "-af", graph, "-f", "null", "-")
        pass
      rescue AudioProcessing::ProcessingFailed
        flunk "FFmpeg refused #{effect.type}: #{graph}"
      end
    end
  end

  test "defaults are inside their own range" do
    AudioProcessing::Effects::ALL.each_value do |effect|
      effect.parameters.each { |name, rule| assert_includes rule.range, rule.default, "#{effect.type}.#{name}" }
    end
  end

  test "a run that takes too long is stopped" do
    started = Time.current
    assert_raises(AudioProcessing::ProcessingFailed) do
      AudioProcessing::Ffmpeg.run("-re", "-f", "lavfi", "-i", "sine=d=30", "-f", "null", "-", timeout: 0.5)
    end
    assert_operator Time.current - started, :<, 5
  end
end
