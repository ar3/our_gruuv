# frozen_string_literal: true

require "rails_helper"

RSpec.describe ObjectMaintainers::Updater do
  let(:organization) { create(:organization) }
  let(:maap_admin) { create(:teammate, :assigned_employee, :maap_manager, organization: organization) }
  let(:maintainer) { create(:teammate, :assigned_employee, organization: organization) }
  let(:peer) { create(:teammate, :assigned_employee, organization: organization) }
  let(:assignment) { create(:assignment, company: organization) }

  before do
    create(:object_maintainer, maintainable: assignment, company_teammate: maintainer, added_by: maap_admin)
  end

  it "lets a MAAP admin set a single maintainer including replacing self-coverage" do
    described_class.new(
      maintainable: assignment,
      actor: maap_admin,
      maintainer_key: "CompanyTeammate_#{peer.id}",
      unrestricted: true
    ).call

    expect(assignment.reload.maintainer).to eq(peer)
  end

  it "lets a maintainer change to a team they belong to" do
    team = create(:team, company: organization)
    create(:team_member, team: team, company_teammate: maintainer)

    described_class.new(
      maintainable: assignment,
      actor: maintainer,
      maintainer_key: "Team_#{team.id}",
      unrestricted: false
    ).call

    expect(assignment.reload.maintainer).to eq(team)
  end

  it "does not let a maintainer abandon coverage to someone else" do
    described_class.new(
      maintainable: assignment,
      actor: maintainer,
      maintainer_key: "CompanyTeammate_#{peer.id}",
      unrestricted: false
    ).call

    expect(assignment.reload.maintainer).to eq(maintainer)
  end
end
