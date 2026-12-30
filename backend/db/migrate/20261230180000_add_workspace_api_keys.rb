# A token with a workspace is an API key: it reaches only that workspace, with at most its role.
class AddWorkspaceApiKeys < ActiveRecord::Migration[8.1]
  def change
    change_table :api_tokens do |t|
      t.references :workspace, type: :uuid, foreign_key: true
      t.string :role
      t.datetime :last_used_at
      t.check_constraint "(workspace_id IS NULL) = (role IS NULL)", name: "api_tokens_key_has_role"
      t.check_constraint "role IN ('editor', 'viewer')", name: "api_tokens_role_check"
    end
  end
end
