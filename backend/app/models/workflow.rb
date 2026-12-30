# A reusable list of operations that can run on any project of its workspace. It says what to do,
# never what a project contains.
class Workflow < ApplicationRecord
  include Discardable

  belongs_to :workspace
  belongs_to :created_by, class_name: "User"

  attr_readonly :workspace_id, :created_by_id

  normalizes :name, with: NORMALIZE_NAME
  normalizes :description, with: NORMALIZE_TEXT
  validates :name, presence: true, length: { maximum: 200 }
  validates :description, length: { maximum: 5_000 }
end
