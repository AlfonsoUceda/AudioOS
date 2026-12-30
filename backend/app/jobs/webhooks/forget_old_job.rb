module Webhooks
  class ForgetOldJob < ApplicationJob
    def perform = ForgetOld.call
  end
end
