# frozen_string_literal: true

class CreateRequiredAssignmentKnownForNows < ActiveRecord::Migration[8.0]
  def change
    create_table :required_assignment_known_for_nows do |t|
      t.references :teammate, null: false, foreign_key: { to_table: :teammates }
      t.references :position, null: false, foreign_key: true
      t.references :assignment, null: false, foreign_key: true
      t.date :revisit_on, null: false
      t.references :acknowledged_by_teammate, foreign_key: { to_table: :teammates }

      t.timestamps
    end

    add_index :required_assignment_known_for_nows,
              [:teammate_id, :position_id, :assignment_id],
              unique: true,
              name: "index_required_assignment_known_for_nows_uniqueness"
  end
end
