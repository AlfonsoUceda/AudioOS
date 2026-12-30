class AddTiming < ActiveRecord::Migration[8.1]
  def change
    # Null is the usual gap, or none before the first segment of a track.
    add_column :segments, :pause_before_ms, :integer
    # How much quieter the track gets while other tracks sound. 0 is not at all.
    add_column :tracks, :duck_db, :integer, null: false, default: 0
  end
end
