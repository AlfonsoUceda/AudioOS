class CreateAudioProjectEngine < ActiveRecord::Migration[8.1]
  def change
    create_table :users, id: :uuid do |t|
      t.string :email, null: false
      t.string :name, null: false
      t.timestamps
      t.index "lower(email)", unique: true, name: "index_users_on_lower_email"
    end

    create_table :api_tokens, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.string :name, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.datetime :expires_at
      t.datetime :revoked_at
      t.timestamps
    end

    create_table :workspaces, id: :uuid do |t|
      t.string :name, null: false
      t.timestamps
    end

    create_table :memberships, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :user, type: :uuid, null: false, foreign_key: true
      t.string :role, null: false
      t.timestamps
      t.index [ :workspace_id, :user_id ], unique: true
      t.check_constraint "role IN ('owner', 'editor', 'viewer')", name: "memberships_role_check"
    end

    create_table :speakers, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.text :description
      t.timestamps
      t.index [ :workspace_id, :name ], unique: true
    end

    create_table :speaker_voices, id: :uuid do |t|
      t.references :speaker, type: :uuid, null: false, foreign_key: true, index: false
      t.string :provider, null: false
      t.string :voice_id, null: false
      t.timestamps
      t.index [ :speaker_id, :provider ], unique: true
    end

    create_table :projects, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true
      t.string :name, null: false
      t.text :description
      t.integer :head_revision_number, null: false, default: 0
      t.timestamps
    end

    create_table :tracks, id: :uuid do |t|
      t.references :project, type: :uuid, null: false, foreign_key: true, index: false
      t.string :name, null: false
      t.integer :position, null: false
      t.datetime :discarded_at
      t.timestamps
      t.index [ :project_id, :position ]
    end

    create_table :segments, id: :uuid do |t|
      t.references :track, type: :uuid, null: false, foreign_key: true, index: false
      t.references :speaker, type: :uuid, foreign_key: true
      t.uuid :current_generation_id
      t.text :text, null: false
      t.integer :position, null: false
      t.datetime :discarded_at
      t.timestamps
      t.index [ :track_id, :position ]
      t.index :current_generation_id
    end

    create_table :assets, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true
      t.references :blob, type: :uuid, null: false, foreign_key: { to_table: :active_storage_blobs }, index: { unique: true }
      t.string :kind, null: false
      t.string :mime_type, null: false
      t.string :codec, null: false
      t.integer :duration_ms, null: false
      t.integer :sample_rate, null: false
      t.integer :channels, null: false
      t.bigint :byte_size, null: false
      t.string :sha256, null: false
      t.jsonb :provenance, null: false, default: {}
      t.jsonb :licensing, null: false, default: {}
      t.datetime :created_at, null: false
    end

    create_table :generations, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :segment, type: :uuid, null: false, foreign_key: true, index: false
      t.references :speaker, type: :uuid, null: false, foreign_key: true
      t.references :requested_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.references :asset, type: :uuid, foreign_key: true, index: { unique: true }
      t.string :status, null: false, default: "queued"
      # Inputs, copied so the record stays true after the segment or speaker changes.
      t.text :text, null: false
      t.string :provider, null: false
      t.string :model, null: false
      t.string :voice_id, null: false
      t.jsonb :options, null: false, default: {}
      # Request identity
      t.string :idempotency_key
      t.string :request_fingerprint, null: false
      t.string :correlation_id
      # Execution
      t.integer :attempts, null: false, default: 0
      t.datetime :started_at
      t.datetime :finished_at
      t.integer :provider_latency_ms
      t.string :provider_request_id
      t.string :model_version
      t.bigint :cost_micros
      t.string :cost_currency
      t.string :error_code
      t.text :error_message
      t.timestamps
      t.index [ :workspace_id, :idempotency_key ], unique: true
      t.index [ :segment_id, :created_at ]
      t.index [ :status, :started_at ]
      t.check_constraint "status IN ('queued', 'processing', 'succeeded', 'failed')", name: "generations_status_check"
      t.check_constraint "(status = 'succeeded') = (asset_id IS NOT NULL)", name: "generations_asset_when_succeeded"
    end
    add_foreign_key :segments, :generations, column: :current_generation_id

    create_table :project_revisions, id: :uuid do |t|
      t.references :project, type: :uuid, null: false, foreign_key: true, index: false
      t.references :author, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.integer :number, null: false
      t.string :operation, null: false
      t.jsonb :details, null: false, default: {}
      t.jsonb :snapshot, null: false
      t.datetime :created_at, null: false
      t.index [ :project_id, :number ], unique: true
    end
  end
end
