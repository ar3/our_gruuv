# frozen_string_literal: true

require "rails_helper"

RSpec.describe Employees::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }
  let(:manager_person) { create(:person, first_name: "Grace", last_name: "Hopper") }
  let(:manager) { CompanyTeammate.find(create(:teammate, person: manager_person, organization: organization).id) }
  let(:department) { create(:department, company: organization, name: "Engineering") }

  it "labels status, manager, department, and permission without raw ids" do
    pills = described_class.pills(
      organization: organization,
      params: {
        status: "active",
        manager_teammate_id: manager.id,
        department_id: department.id,
        permission: "employment_mgmt"
      }
    )
    labels = pills.map(&:label)
    expect(labels).to include(
      "Active",
      manager_person.display_name,
      "Engineering",
      "Employment Management"
    )
    expect(labels).not_to include("Manager #{manager.id}")
    expect(labels).not_to include("Department #{department.id}")
  end

  it "returns All when only chrome params remain" do
    pills = described_class.pills(
      organization: organization,
      params: { view: "list", sort: "name", direction: "asc", spotlight: "none" }
    )
    expect(pills.map(&:label)).to eq(["All"])
  end
end
