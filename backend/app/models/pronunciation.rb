# How voices should say a word or name, written the way it sounds, such as "oo-THEH-dah" for "Uceda".
# It holds for a whole workspace, because the same names come back in many projects.
class Pronunciation < ApplicationRecord
  MOST = 100 # As many as the studio lists.

  belongs_to :workspace

  normalizes :written, :spoken, with: NORMALIZE_NAME
  validates :written, presence: true, length: { maximum: 100 }, uniqueness: { scope: :workspace_id }
  validates :written, format: { with: /\A.*[\p{L}\p{N}].*\z/m, message: "must have a letter or a digit" }, allow_blank: true
  validates :spoken, presence: true, length: { maximum: 200 }
end
