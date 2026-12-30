class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # PostgreSQL text cannot hold NUL bytes.
  NORMALIZE_TEXT = -> { _1.delete("\u0000") }
  NORMALIZE_NAME = -> { _1.delete("\u0000").strip }
end
