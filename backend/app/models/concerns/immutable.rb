# Records that may be created but never changed or destroyed through Active Record.
module Immutable
  extend ActiveSupport::Concern

  def readonly? = persisted? || super
end
