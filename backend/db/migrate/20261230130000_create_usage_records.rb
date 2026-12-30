class CreateUsageRecords < ActiveRecord::Migration[8.1]
  def change
    create_table :usage_records, id: :uuid do |t|
      t.references :workspace, type: :uuid, null: false, foreign_key: true, index: false
      t.references :project, type: :uuid, null: false, foreign_key: true
      t.references :generation, type: :uuid, null: false, foreign_key: true, index: false
      t.integer :attempt, null: false
      t.string :provider, null: false
      t.string :model, null: false
      t.integer :characters, null: false
      t.bigint :cost_micros
      t.string :cost_currency
      t.datetime :created_at, null: false
      t.index [ :generation_id, :attempt ], unique: true
      t.index [ :workspace_id, :created_at ]
      t.check_constraint "(cost_micros IS NULL) = (cost_currency IS NULL)", name: "usage_records_cost_has_currency"
    end
  end
end
