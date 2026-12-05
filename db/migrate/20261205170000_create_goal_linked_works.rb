# frozen_string_literal: true

class CreateGoalLinkedWorks < ActiveRecord::Migration[7.2]
  def change
    create_table :goal_linked_works do |t|
      t.references :goal, null: false, foreign_key: true
      t.string :source, null: false
      t.string :object_type, null: false
      t.string :external_id, null: false
      t.string :url
      t.string :title, null: false
      t.string :assignee_name
      t.date :due_on
      t.boolean :completed, null: false, default: false
      t.datetime :last_synced_at
      t.text :last_sync_error
      t.references :linked_by, foreign_key: { to_table: :teammates }
      t.timestamps
    end

    add_index :goal_linked_works,
              [:goal_id, :source, :object_type, :external_id],
              unique: true,
              name: "index_goal_linked_works_on_goal_and_external_object"
    add_index :goal_linked_works, [:source, :external_id]
  end
end
