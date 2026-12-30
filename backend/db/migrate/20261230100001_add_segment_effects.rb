class AddSegmentEffects < ActiveRecord::Migration[8.1]
  def change
    # An ordered list of { type, params }.
    add_column :segments, :effects, :jsonb, null: false, default: []

    create_table :processed_takes, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true
      t.references :source_asset, type: :uuid, null: false, foreign_key: { to_table: :assets }, index: false
      t.references :asset, type: :uuid, foreign_key: true, index: { unique: true }
      t.jsonb :effects, null: false
      t.string :fingerprint, null: false
      t.string :status, null: false, default: "queued"
      t.string :correlation_id
      t.integer :attempts, null: false, default: 0
      t.datetime :started_at
      t.datetime :finished_at
      t.string :error_code
      t.text :error_message
      t.timestamps
      t.index [ :source_asset_id, :fingerprint ], unique: true
      t.index [ :status, :started_at ]
      t.check_constraint "status IN ('queued', 'processing', 'succeeded', 'failed')", name: "processed_takes_status_check"
      t.check_constraint "(status = 'succeeded') = (asset_id IS NOT NULL)", name: "processed_takes_asset_when_succeeded"
    end
  end
end
