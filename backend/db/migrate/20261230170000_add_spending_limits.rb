class AddSpendingLimits < ActiveRecord::Migration[8.1]
  def change
    add_column :workspaces, :monthly_limit_micros, :bigint
    add_check_constraint :workspaces, "monthly_limit_micros >= 0", name: "workspaces_limit_not_negative"

    # What work in progress can still cost. Null when it is unknown.
    add_column :generations, :max_cost_micros, :bigint
    add_column :agent_sessions, :max_cost_micros, :bigint

    # The agent's language model costs money too, but has no generation, attempt or characters.
    add_reference :usage_records, :agent_session, type: :uuid, foreign_key: true
    change_column_null :usage_records, :generation_id, true
    change_column_null :usage_records, :attempt, true
    change_column_null :usage_records, :characters, true
    add_check_constraint :usage_records,
      "(agent_session_id IS NULL AND generation_id IS NOT NULL AND attempt IS NOT NULL AND characters IS NOT NULL) OR " \
      "(agent_session_id IS NOT NULL AND generation_id IS NULL AND attempt IS NULL AND characters IS NULL)",
      name: "usage_records_one_source"
  end
end
