# Behaves like the mock provider, but runs a block before returning each result.
class ScriptedProvider < AudioProviders::Mock
  attr_reader :calls

  def initialize(&script)
    @script = script
    @calls = 0
  end

  def generate_speech(**)
    @calls += 1
    speech = super
    replacement = @script.call(@calls)
    replacement.is_a?(AudioProviders::Speech) ? replacement : speech
  end

  def self.install(&) = new(&).tap { AudioProviders.registry = AudioProviders::Registry.new("mock" => _1) }
end
