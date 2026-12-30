class CreateWorkflows < ActiveRecord::Migration[8.1]
  def change
    create_table :workflows, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :created_by, type: :uuid, null: false, foreign_key: { to_table: :users }
      t.string :name, null: false
      t.text :description
      t.jsonb :steps, null: false
      # Increases whenever the steps change.
      t.integer :version, null: false, default: 1
      t.datetime :discarded_at
      t.timestamps
      t.index [ :workspace_id, :created_at ]
    end
  end
end
