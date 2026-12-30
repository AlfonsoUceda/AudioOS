# An immutable snapshot of a project's logical state. Audio is referenced, never copied.
class ProjectRevision < ApplicationRecord
  include Immutable

  belongs_to :project
  belongs_to :author, class_name: "User"

  validates :number, :operation, presence: true
end
