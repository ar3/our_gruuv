# frozen_string_literal: true

class AddTeamTypesAndPolymorphicObjectMaintainers < ActiveRecord::Migration[8.0]
  def up
    add_column :teams, :team_type, :string, null: false, default: "general"
    add_index :teams, :team_type

    # Hard cutover: wipe person-only maintainers; re-setup as polymorphic single maintainer.
    execute "DELETE FROM object_maintainers"

    remove_foreign_key :object_maintainers, column: :company_teammate_id
    remove_index :object_maintainers, name: "index_object_maintainers_unique_membership"
    remove_index :object_maintainers, name: "index_object_maintainers_on_teammate_and_type"
    remove_index :object_maintainers, column: :company_teammate_id

    remove_column :object_maintainers, :company_teammate_id

    add_column :object_maintainers, :maintainer_type, :string, null: false
    add_column :object_maintainers, :maintainer_id, :bigint, null: false

    add_index :object_maintainers,
              [ :maintainable_type, :maintainable_id ],
              unique: true,
              name: "index_object_maintainers_unique_maintainable"
    add_index :object_maintainers,
              [ :maintainer_type, :maintainer_id ],
              name: "index_object_maintainers_on_maintainer"
  end

  def down
    remove_index :object_maintainers, name: "index_object_maintainers_unique_maintainable"
    remove_index :object_maintainers, name: "index_object_maintainers_on_maintainer"

    remove_column :object_maintainers, :maintainer_type
    remove_column :object_maintainers, :maintainer_id

    add_column :object_maintainers, :company_teammate_id, :bigint, null: false
    add_index :object_maintainers, :company_teammate_id
    add_index :object_maintainers,
              [ :company_teammate_id, :maintainable_type ],
              name: "index_object_maintainers_on_teammate_and_type"
    add_index :object_maintainers,
              [ :maintainable_type, :maintainable_id, :company_teammate_id ],
              unique: true,
              name: "index_object_maintainers_unique_membership"
    add_foreign_key :object_maintainers, :teammates, column: :company_teammate_id

    remove_index :teams, :team_type
    remove_column :teams, :team_type
  end
end
