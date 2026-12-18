# frozen_string_literal: true

class AddToldInPersonToTeammateMilestones < ActiveRecord::Migration[8.0]
  def change
    add_column :teammate_milestones, :told_in_person_at, :datetime
    add_reference :teammate_milestones, :told_in_person_by_teammate,
                  foreign_key: { to_table: :teammates }, index: true
  end
end
