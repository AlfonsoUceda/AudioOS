module Workflows
  class WakeOverdueJob < ApplicationJob
    def perform = WakeOverdue.call
  end
end
