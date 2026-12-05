# frozen_string_literal: true

class AddParentExternalIdToGoalLinkedWorks < ActiveRecord::Migration[7.2]
  def change
    add_column :goal_linked_works, :parent_external_id, :string
    add_index :goal_linked_works, [:source, :parent_external_id]
  end
end
