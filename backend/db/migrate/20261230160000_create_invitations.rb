class CreateInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :invitations, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :invited_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.string :email, null: false
      t.string :role, null: false
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :accepted_at
      t.datetime :revoked_at
      t.timestamps
      t.index :token_digest, unique: true
      # One open link per person and workspace. A new one replaces it.
      t.index [ :workspace_id, :email ], unique: true, where: "accepted_at IS NULL AND revoked_at IS NULL",
                                         name: "index_invitations_on_open_email"
      t.check_constraint "role IN ('editor', 'viewer')", name: "invitations_role_check"
    end
  end
end
