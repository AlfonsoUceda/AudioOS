module Agents
  class FailStalledJob < ApplicationJob
    def perform = FailStalled.call
  end
end
