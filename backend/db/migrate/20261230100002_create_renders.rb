class CreateRenders < ActiveRecord::Migration[8.1]
  def change
    create_table :renders, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true
      t.references :project, type: :uuid, null: false, foreign_key: true, index: false
      t.references :project_revision, type: :uuid, null: false, foreign_key: true, index: false
      t.references :requested_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.references :asset, type: :uuid, foreign_key: true, index: { unique: true }
      t.jsonb :settings, null: false
      t.string :fingerprint, null: false
      t.string :status, null: false, default: "queued"
      t.string :correlation_id
      t.integer :attempts, null: false, default: 0
      t.datetime :started_at
      t.datetime :finished_at
      t.string :error_code
      t.text :error_message
      t.timestamps
      t.index [ :project_revision_id, :fingerprint ], unique: true
      t.index [ :project_id, :created_at ]
      t.index [ :status, :started_at ]
      t.check_constraint "status IN ('queued', 'processing', 'succeeded', 'failed')", name: "renders_status_check"
      t.check_constraint "(status = 'succeeded') = (asset_id IS NOT NULL)", name: "renders_asset_when_succeeded"
    end
  end
end
