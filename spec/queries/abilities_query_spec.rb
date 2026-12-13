# frozen_string_literal: true

require "rails_helper"

RSpec.describe AbilitiesQuery, type: :query do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let(:policy_scope) { Ability.all }

  describe "#call" do
    it "filters to abilities I've attained" do
      attained = create(:ability, company: organization, name: "Attained Ability")
      other = create(:ability, company: organization, name: "Other Ability")
      create(:teammate_milestone, company_teammate: teammate, ability: attained, milestone_level: 1)

      query = described_class.new(
        organization,
        { attained: "me" },
        current_teammate: teammate,
        policy_scope: policy_scope
      )
      results = query.call
      expect(results).to include(attained)
      expect(results).not_to include(other)
    end

    it "filters to abilities required for current and future positions" do
      tenure = create(:employment_tenure, company: organization, company_teammate: teammate)
      current_required = create(:ability, company: organization, name: "Current Required")
      future_required = create(:ability, company: organization, name: "Future Required")
      unrelated = create(:ability, company: organization, name: "Unrelated")
      create(:position_ability, position: tenure.position, ability: current_required, milestone_level: 2)

      future_level = create(:position_level, position_major_level: tenure.position.title.position_major_level, level: "8.0")
      future = create(:position, title: tenure.position.title, position_level: future_level)
      create(:position_ability, position: future, ability: future_required, milestone_level: 1)
      teammate.update!(next_goal_position: future)

      current_only = described_class.new(
        organization,
        { required_for: "current" },
        current_teammate: teammate,
        policy_scope: policy_scope
      ).call
      expect(current_only).to include(current_required)
      expect(current_only).not_to include(future_required, unrelated)

      both = described_class.new(
        organization,
        { required_for: "current_and_future" },
        current_teammate: teammate,
        policy_scope: policy_scope
      ).call
      expect(both).to include(current_required, future_required)
      expect(both).not_to include(unrelated)
    end

    it "maps legacy milestones_desc to ascending milestones sort" do
      query = described_class.new(
        organization,
        { sort: "milestones_desc" },
        current_teammate: teammate,
        policy_scope: policy_scope
      )
      query.call
      expect(query.current_sort_field).to eq("milestones")
      expect(query.current_direction).to eq("asc")
    end
  end
end
