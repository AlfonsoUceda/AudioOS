class CreateWebhooks < ActiveRecord::Migration[8.1]
  def change
    create_table :webhook_endpoints, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true
      t.references :created_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.string :url, null: false
      t.string :events, array: true, null: false
      t.datetime :disabled_at
      t.string :disabled_reason
      t.timestamps
      t.check_constraint "(disabled_at IS NULL) = (disabled_reason IS NULL)", name: "webhook_endpoints_reason_when_disabled"
    end

    create_table :webhook_deliveries, id: :uuid do |t|
      t.references :webhook_endpoint, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :event, null: false
      t.jsonb :payload, null: false
      t.string :status, null: false, default: "pending"
      t.integer :attempts, null: false, default: 0
      t.datetime :next_attempt_at
      t.integer :response_status
      t.string :error
      t.datetime :finished_at
      t.timestamps
      t.index [ :webhook_endpoint_id, :created_at ]
      t.index [ :status, :next_attempt_at ]
      t.check_constraint "status IN ('pending', 'succeeded', 'failed')", name: "webhook_deliveries_status_check"
      t.check_constraint "(status = 'pending') = (next_attempt_at IS NOT NULL)", name: "webhook_deliveries_next_attempt_while_pending"
    end
  end
end
