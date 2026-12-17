# frozen_string_literal: true

require "rails_helper"

RSpec.describe MaapCleanupInbox::Builder do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }

  def create_mismatched_tenure!
    other_title = create(:title, company: organization)
    seat = create(:seat, title: other_title, seat_needed_by: Date.current + 2.months)
    # Factory builds a position with a different title than the seat → mismatch.
    create(
      :employment_tenure,
      company: organization,
      company_teammate: teammate,
      seat: seat,
      ended_at: nil
    )
  end

  def seat_section(sections)
    sections.find { |section| section.key == :seat_position_alignment }
  end

  def proposals_section(sections)
    sections.find { |section| section.key == :submitted_maap_proposals }
  end

  def required_assignment_section(sections)
    sections.find { |section| section.key == :required_assignment_alignment }
  end

  def create_missing_required_gap!(for_teammate: teammate, manager: nil, assignment_title: "Backend Development")
    tenure = create(
      :employment_tenure,
      company: organization,
      company_teammate: for_teammate,
      started_at: 1.month.ago,
      manager_teammate: manager
    )
    assignment = create(:assignment, company: organization, title: assignment_title)
    create(:position_assignment, position: tenure.position, assignment: assignment, assignment_type: "required")
    [tenure, assignment]
  end

  it "returns submitted proposals and seat ↔ position sections collapsed by default" do
    create_mismatched_tenure!

    sections = described_class.call(organization: organization)
    subtype = seat_section(sections).subtypes.first

    expect(sections.map(&:key)).to eq(%i[submitted_maap_proposals seat_position_alignment required_assignment_alignment])
    expect(subtype.key).to eq(:mismatched_seat_position)
    expect(subtype.count).to eq(1)
    expect(subtype.expanded).to be(false)
    expect(subtype.items).to be_empty
  end

  it "includes mismatched tenure rows when the subtype is expanded" do
    tenure = create_mismatched_tenure!

    sections = described_class.call(
      organization: organization,
      expanded_subtype_keys: [:mismatched_seat_position]
    )
    subtype = seat_section(sections).subtypes.first
    item = subtype.items.first

    expect(subtype.expanded).to be(true)
    expect(subtype.count).to eq(1)
    expect(item.person_name).to eq(person.display_name)
    expect(item.title).to eq("#{tenure.seat.display_name} ↔ #{tenure.position.title.display_name}")
    expect(item.title).not_to include(tenure.position.position_level.level)
    expect(item.actions.map(&:label)).to eq([
      "Change #{person.casual_name}'s Seat",
      "Add Positions to #{tenure.seat.display_name}"
    ])
    expect(item.actions.map(&:url)).to eq([
      Rails.application.routes.url_helpers.edit_organization_company_teammate_employment_tenure_path(
        organization,
        teammate,
        tenure
      ),
      Rails.application.routes.url_helpers.manage_titles_organization_seat_path(organization, tenure.seat)
    ])
    expect(item.actions.map(&:disabled)).to eq([false, false])
  end

  it "disables seat-title actions when the viewer cannot manage MAAP" do
    tenure = create_mismatched_tenure!

    sections = described_class.call(
      organization: organization,
      viewing_teammate: teammate,
      expanded_subtype_keys: [:mismatched_seat_position]
    )
    item = seat_section(sections).subtypes.first.items.first
    seat_action = item.actions.find { |action| action.label.start_with?("Add Positions") }
    seat_change = item.actions.find { |action| action.label.start_with?("Change") }

    expect(seat_change.disabled).to be(false)
    expect(seat_action.disabled).to be(true)
    expect(seat_action.disabled_reason).to include("MAAP manage permission")
    expect(tenure).to be_present
  end

  it "includes submitted create and edit proposals when expanded" do
    assignment = create(:assignment, company: organization, title: "Live Assignment")
    create(
      :maap_proposal,
      :submitted,
      assignment: assignment,
      proposer: teammate,
      proposed_payload: {
        "schema_version" => 2,
        "title" => "Edited Title",
        "tagline" => "tag",
        "outcomes" => [],
        "ability_milestones" => [],
        "consumer_assignment_ids" => [],
        "supplier_assignment_ids" => []
      }
    )
    create(
      :maap_proposal,
      :create_kind,
      :submitted,
      organization: organization,
      proposer: teammate,
      proposed_payload: {
        "schema_version" => 2,
        "title" => "Brand New",
        "tagline" => "tag",
        "outcomes" => [],
        "ability_milestones" => [],
        "consumer_assignment_ids" => [],
        "supplier_assignment_ids" => []
      }
    )
    create(
      :maap_proposal,
      :ability_create,
      :submitted,
      organization: organization,
      proposer: teammate,
      proposed_payload: {
        "schema_version" => 1,
        "name" => "New Ability Create",
        "description" => "desc",
        "milestone_1_description" => "m1"
      }
    )
    create(
      :maap_proposal,
      :title_create,
      :submitted,
      organization: organization,
      proposer: teammate,
      proposed_payload: MaapProposals::TitlePayload.blank_for_create(company: organization).to_h.merge(
        "external_title" => "Suggested New Title"
      )
    )
    create(
      :maap_proposal,
      :position_create,
      :submitted,
      organization: organization,
      proposer: teammate
    )

    sections = described_class.call(
      organization: organization,
      expanded_subtype_keys: [:submitted_maap_proposals]
    )
    subtype = proposals_section(sections).subtypes.first

    expect(subtype.count).to eq(5)
    expect(subtype.label).to include("MAAP proposals awaiting apply or reject")
    expect(subtype.items.map(&:title)).to include(
      "Edit: Edited Title",
      "Create: Brand New",
      "Create: New Ability Create",
      "Create: Suggested New Title"
    )
    expect(subtype.items.flat_map { |item| item.actions.map(&:label) }).to all(eq("Review proposal"))
    ability_create_item = subtype.items.find { |item| item.title == "Create: New Ability Create" }
    expect(ability_create_item.actions.first.url).to include("/maap_ability_creates/")
    title_create_item = subtype.items.find { |item| item.title == "Create: Suggested New Title" }
    expect(title_create_item.subtitle).to include("new Title")
    expect(title_create_item.actions.first.url).to include("/maap_title_creates/")
    position_create_item = subtype.items.find { |item| item.subtitle.include?("new Position") }
    expect(position_create_item.actions.first.url).to include("/maap_position_creates/")
  end

  it "ignores ended tenures and matching seat/position pairs" do
    matching_title = create(:title, company: organization)
    matching_seat = create(:seat, title: matching_title, seat_needed_by: Date.current + 3.months)
    create(
      :employment_tenure,
      :with_seat,
      company: organization,
      company_teammate: teammate,
      seat: matching_seat,
      ended_at: nil
    )

    other_teammate = create(:teammate, :assigned_employee, organization: organization)
    other_title = create(:title, company: organization)
    mismatched_seat = create(:seat, title: other_title, seat_needed_by: Date.current + 4.months)
    create(
      :employment_tenure,
      company: organization,
      company_teammate: other_teammate,
      seat: mismatched_seat,
      ended_at: 1.day.ago
    )

    sections = described_class.call(organization: organization)
    expect(seat_section(sections).subtypes.first.count).to eq(0)
  end

  it "lists missing required Assignment rows for people the viewer can set Day-to-Day for" do
    manager = create(:teammate, :assigned_employee, organization: organization)
    report = create(:teammate, :assigned_employee, organization: organization)
    outsider = create(:teammate, :assigned_employee, organization: organization)
    create_missing_required_gap!(for_teammate: report, manager: manager, assignment_title: "Report Gap")
    create_missing_required_gap!(for_teammate: outsider, assignment_title: "Outsider Gap")

    sections = described_class.call(
      organization: organization,
      viewing_teammate: manager,
      expanded_subtype_keys: [:missing_required_assignments]
    )
    subtype = required_assignment_section(sections).subtypes.first

    expect(subtype.count).to eq(1)
    expect(subtype.badges.map { |badge| [badge.label, badge.count] }).to eq([["Uncovered", 1], ["Known for now", 0]])
    expect(subtype.items.map(&:person_name)).to eq([report.person.display_name])
    expect(subtype.items.first.lines).to include("Report Gap")
    expect(subtype.items.first.actions.map(&:label)).to include(
      "Set #{report.person.casual_name}'s Day-to-Day Assignments",
      "Keep required Assignments aligned"
    )
  end

  it "keeps known-for-now teammates on the row and counts them separately" do
    manager = create(:teammate, :assigned_employee, organization: organization)
    report = create(:teammate, :assigned_employee, organization: organization)
    tenure, assignment = create_missing_required_gap!(for_teammate: report, manager: manager)
    revisit_on = Date.current + 12.days
    create(:required_assignment_known_for_now,
      teammate: report,
      position: tenure.position,
      assignment: assignment,
      revisit_on: revisit_on)

    sections = described_class.call(
      organization: organization,
      viewing_teammate: manager,
      expanded_subtype_keys: [:missing_required_assignments]
    )
    subtype = required_assignment_section(sections).subtypes.first
    item = subtype.items.first

    expect(subtype.count).to eq(1)
    expect(subtype.badges.map { |badge| [badge.label, badge.count] }).to eq([["Uncovered", 0], ["Known for now", 1]])
    expect(item.lines.join).to include("known for now until #{revisit_on.strftime('%B %d, %Y')}")
    curiosity = item.actions.find { |action| action.label == "Keep required Assignments aligned" }
    expect(curiosity.disabled).to be(true)
    expect(item.known_for_now_write.submit_label).to eq("Update revisit date")
  end
end
