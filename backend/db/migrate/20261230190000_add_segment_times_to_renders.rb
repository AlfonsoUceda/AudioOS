class AddSegmentTimesToRenders < ActiveRecord::Migration[8.1]
  def change
    add_column :renders, :segment_times, :jsonb
  end
end
