class AddPronunciationsAndVoicePreviews < ActiveRecord::Migration[8.1]
  def change
    create_table :pronunciations, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.string :written, null: false
      t.string :spoken, null: false
      t.timestamps
      t.index [ :workspace_id, :written ], unique: true
    end
    # What the provider was asked to say, where it differs from the segment's text.
    add_column :generations, :spoken_text, :text

    create_table :voice_previews, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :requested_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.references :asset, type: :uuid, foreign_key: true, index: { unique: true }
      t.string :status, null: false, default: "queued"
      t.string :provider, null: false
      t.string :model, null: false
      t.string :voice_id, null: false
      t.text :text, null: false
      t.bigint :max_cost_micros
      t.integer :attempts, null: false, default: 0
      t.datetime :started_at
      t.datetime :finished_at
      t.string :error_code
      t.text :error_message
      t.timestamps
      t.index [ :workspace_id, :provider, :model, :voice_id, :text ], unique: true, name: "index_voice_previews_on_request"
      t.index [ :status, :started_at ]
      t.check_constraint "(status = 'succeeded') = (asset_id IS NOT NULL)", name: "voice_previews_asset_when_succeeded"
    end

    # A preview belongs to a workspace and not to a project.
    change_column_null :usage_records, :project_id, true
    add_reference :usage_records, :voice_preview, type: :uuid, foreign_key: true, index: false
    add_index :usage_records, [ :voice_preview_id, :attempt ], unique: true
    remove_check_constraint :usage_records, name: "usage_records_one_source", expression: <<~SQL.squish
      agent_session_id IS NULL AND generation_id IS NOT NULL AND attempt IS NOT NULL AND characters IS NOT NULL OR
      agent_session_id IS NOT NULL AND generation_id IS NULL AND attempt IS NULL AND characters IS NULL
    SQL
    add_check_constraint :usage_records, <<~SQL.squish, name: "usage_records_one_source"
      num_nonnulls(generation_id, agent_session_id, voice_preview_id) = 1
      AND (agent_session_id IS NULL) = (attempt IS NOT NULL)
      AND (agent_session_id IS NULL) = (characters IS NOT NULL)
      AND (voice_preview_id IS NULL) = (project_id IS NOT NULL)
    SQL
  end
end
