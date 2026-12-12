# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::RelevantToMeFilter do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:other_person) { create(:person) }
  let!(:teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let!(:other_teammate) { create(:teammate, :unassigned_employee, person: other_person, organization: organization) }
  let(:relation) { Document.unarchived.viewable_by(teammate) }

  def titles_for(docs)
    described_class.apply(docs, teammate: teammate).pluck(:title)
  end

  it "includes docs I own and excludes organization-owned docs I do not own" do
    mine = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Mine")
    org_owned = create(:document, :with_text_block, organization: organization, owner: organization, title: "Org Owned")
    other = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Other")

    expect(titles_for(relation)).to include(mine.title)
    expect(titles_for(relation)).not_to include(org_owned.title)
    expect(titles_for(relation)).not_to include(other.title)
  end

  it "includes docs linked to my active assignments, abilities, teams, departments, or me" do
    assignment = create(:assignment, company: organization)
    create(:assignment_tenure, teammate: teammate, assignment: assignment, anticipated_energy_percentage: 25)
    ability = create(:ability, company: organization)
    create(:teammate_milestone, company_teammate: teammate, ability: ability, milestone_level: 1)
    team = create(:team, company: organization)
    create(:team_member, team: team, company_teammate: teammate)
    department = create(:department, company: organization)

    linked_assignment = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Via Assignment")
    linked_assignment.document_links.create!(linkable: assignment)
    linked_ability = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Via Ability")
    linked_ability.document_links.create!(linkable: ability)
    linked_team = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Via Team")
    linked_team.document_links.create!(linkable: team)
    linked_department = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Via Department")
    linked_department.document_links.create!(linkable: department)
    linked_me = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Via Me")
    linked_me.document_links.create!(linkable: teammate)
    unrelated = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Unrelated")

    allow(Document).to receive(:department_ids_for_teammate).with(teammate).and_return([department.id])

    titles = titles_for(relation)
    expect(titles).to include(
      linked_assignment.title,
      linked_ability.title,
      linked_team.title,
      linked_department.title,
      linked_me.title
    )
    expect(titles).not_to include(unrelated.title)
  end

  it "includes docs owned by my teams or departments" do
    team = create(:team, company: organization)
    create(:team_member, team: team, company_teammate: teammate)
    department = create(:department, company: organization)
    team_owned = create(:document, :with_text_block, organization: organization, owner: team, title: "Team Owned")
    department_owned = create(:document, :with_text_block, organization: organization, owner: department, title: "Department Owned")

    allow(Document).to receive(:department_ids_for_teammate).with(teammate).and_return([department.id])

    titles = titles_for(relation)
    expect(titles).to include(team_owned.title, department_owned.title)
  end
end
