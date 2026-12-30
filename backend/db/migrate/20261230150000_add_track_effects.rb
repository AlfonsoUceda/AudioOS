class AddTrackEffects < ActiveRecord::Migration[8.1]
  # An ordered list of { type, params }, applied to every segment of the track after its own.
  def change = add_column(:tracks, :effects, :jsonb, null: false, default: [])
end
