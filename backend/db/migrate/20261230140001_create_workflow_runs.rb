class CreateWorkflowRuns < ActiveRecord::Migration[8.1]
  def change
    create_table :workflow_runs, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true
      t.references :project, type: :uuid, null: false, foreign_key: true, index: false
      t.references :workflow, type: :uuid, null: false, foreign_key: true
      t.integer :workflow_version, null: false
      t.references :requested_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.references :cancelled_by, type: :uuid, foreign_key: { to_table: :users }
      t.string :status, null: false, default: "running"
      t.string :correlation_id
      # When a running run should be looked at next.
      t.datetime :wake_at
      t.datetime :finished_at
      t.timestamps
      t.index [ :project_id, :created_at ]
      t.index :project_id, unique: true, where: "status IN ('running', 'awaiting_approval')",
                           name: "index_workflow_runs_one_active_per_project"
      t.index [ :status, :wake_at ]
      t.check_constraint "status IN ('running', 'awaiting_approval', 'succeeded', 'failed', 'rejected', 'cancelled')",
                         name: "workflow_runs_status_check"
      t.check_constraint "status <> 'running' OR wake_at IS NOT NULL", name: "workflow_runs_wake_while_running"
    end

    create_table :workflow_step_runs, id: :uuid do |t|
      t.references :workflow_run, type: :uuid, null: false, foreign_key: true, index: false
      t.integer :position, null: false
      # Copied from the workflow, which may change later.
      t.string :operation, null: false
      t.jsonb :params, null: false
      t.jsonb :condition
      t.string :on_failure, null: false
      t.integer :retries, null: false
      # Progress
      t.string :status, null: false, default: "pending"
      t.integer :attempts, null: false, default: 0
      t.jsonb :output, null: false, default: {}
      t.string :error_code
      t.text :error_message
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
      t.index [ :workflow_run_id, :position ], unique: true
      t.check_constraint(
        "status IN ('pending', 'running', 'awaiting_approval', 'succeeded', 'skipped', 'failed', 'rejected', 'cancelled')",
        name: "workflow_step_runs_status_check"
      )
    end

    create_table :approvals, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :project, type: :uuid, null: false, foreign_key: true
      t.references :workflow_step_run, type: :uuid, null: false, foreign_key: true
      t.string :kind, null: false
      t.text :message, null: false
      t.jsonb :estimate, null: false, default: {}
      # What exactly is being approved, so that it cannot change unnoticed.
      t.jsonb :scope, null: false, default: {}
      t.integer :revision_number, null: false
      t.string :status, null: false, default: "pending"
      t.references :decided_by, type: :uuid, foreign_key: { to_table: :users }
      t.datetime :decided_at
      t.text :note
      t.timestamps
      t.index [ :workspace_id, :status, :created_at ]
      t.index :workflow_step_run_id, unique: true, where: "status = 'pending'", name: "index_approvals_one_pending_per_step"
      t.check_constraint "kind IN ('review', 'cost')", name: "approvals_kind_check"
      t.check_constraint "status IN ('pending', 'approved', 'rejected', 'outdated', 'cancelled')", name: "approvals_status_check"
      t.check_constraint "(status IN ('approved', 'rejected')) = (decided_by_id IS NOT NULL)", name: "approvals_decided_by_someone"
    end
  end
end
