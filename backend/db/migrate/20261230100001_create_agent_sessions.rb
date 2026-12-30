class CreateAgentSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :agent_sessions, id: :uuid do |t|
      t.references :project, type: :uuid, null: false, foreign_key: true, index: false
      t.references :requested_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.references :focus_segment, type: :uuid, foreign_key: { to_table: :segments }
      t.text :instruction, null: false
      t.string :correlation_id
      t.string :status, null: false, default: "planning"
      # Plan
      t.string :planner, null: false
      t.string :planner_version, null: false
      t.integer :base_revision_number
      t.text :reply
      t.jsonb :steps, null: false, default: []
      t.jsonb :estimate, null: false, default: {}
      t.jsonb :changes_preview
      # Decision and outcome
      t.references :decided_by, type: :uuid, foreign_key: { to_table: :users }
      t.datetime :decided_at
      t.integer :result_revision_number
      t.uuid :generation_ids, array: true, null: false, default: []
      t.string :error_code
      t.text :error_message
      t.timestamps
      t.index [ :project_id, :created_at ]
      t.index [ :status, :created_at ]
      t.check_constraint(
        "status IN ('planning', 'answered', 'awaiting_approval', 'applied', 'rejected', 'outdated', 'failed')",
        name: "agent_sessions_status_check"
      )
      t.check_constraint "(status IN ('applied', 'rejected')) = (decided_by_id IS NOT NULL)",
                         name: "agent_sessions_decided_by_someone"
    end
  end
end
