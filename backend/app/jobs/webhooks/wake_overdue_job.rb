module Webhooks
  class WakeOverdueJob < ApplicationJob
    def perform = WakeOverdue.call
  end
end
