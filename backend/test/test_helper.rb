ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
Dir[File.join(__dir__, "support/*.rb")].each { require _1 }

ActionDispatch::IntegrationTest.include(ApiRequests)

module ActiveSupport
  class TestCase
    include ActiveJob::TestHelper
    include DomainFactory
    include AudioMeasures

    parallelize(workers: :number_of_processors)

    setup do
      AudioProviders.registry = AudioProviders::Registry.new("mock" => AudioProviders::Mock.new)
      AgentPlanners.current = AgentPlanners::Rules.new
    end
  end
end
