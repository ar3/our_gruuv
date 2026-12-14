# frozen_string_literal: true

require "rails_helper"

RSpec.describe AgentTools::GetAssignment, type: :service do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }
  let(:context) do
    AgentTools::Context.new(
      organization: organization,
      person: person,
      company_teammate: teammate
    )
  end
  let(:assignment) do
    create(
      :assignment,
      company: organization,
      title: "Engineering Flow Architect",
      tagline: "Own the flow",
      handbook: "Docs"
    )
  end
  let(:ability) { create(:ability, company: organization, name: "Software Investigation") }
  let(:major) { create(:position_major_level, major_level: 2, set_name: "Base-#{SecureRandom.hex(4)}") }
  let(:level) { create(:position_level, position_major_level: major, level: "2.1") }
  let(:title) { create(:title, company: organization, position_major_level: major, external_title: "Engineer") }
  let!(:position) { create(:position, title: title, position_level: level) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:assignment_outcome, assignment: assignment, description: "Smooth delivery")
    create(:assignment_ability, assignment: assignment, ability: ability, milestone_level: 4)
    create(
      :position_assignment,
      :required,
      position: position,
      assignment: assignment,
      min_estimated_energy: 30,
      max_estimated_energy: 50
    )
  end

  it "returns body fields, ability links, and reverse positions" do
    path = AgentTools::RecordPaths.assignment_path(context, assignment)
    result = described_class.call(context: context, path: path)

    expect(result.ok?).to be(true)
    row = result.data[:assignment]
    expect(row).to include(
      title: "Engineering Flow Architect",
      tagline: "Own the flow",
      handbook: nil,
      required_activities: nil,
      handbook_documents: [],
      outcomes: ["Smooth delivery"]
    )
    expect(row[:abilities]).to contain_exactly(
      hash_including(name: "Software Investigation", milestone_level: 4)
    )
    expect(row[:abilities].first.keys).to contain_exactly(:name, :path, :milestone_level)
    expect(row[:positions]).to contain_exactly(
      hash_including(
        display_name: position.display_name,
        assignment_type: "required",
        min_estimated_energy: 30,
        max_estimated_energy: 50
      )
    )
  end

  it "prefers linked Playbook/Handbook docs over the handbook blob" do
    document = create(
      :document,
      :with_text_block,
      :linked_to_assignment,
      organization: organization,
      owner: teammate,
      assignment: assignment,
      kind: "playbook",
      title: "Flow Playbook",
      body: "Run the weekly flow review."
    )
    path = AgentTools::RecordPaths.assignment_path(context, assignment)

    result = described_class.call(context: context, path: path)

    expect(result.ok?).to be(true)
    row = result.data[:assignment]
    expect(row[:handbook]).to be_nil
    expect(row[:handbook_documents]).to contain_exactly(
      hash_including(
        title: "Flow Playbook",
        kind: "playbook",
        kind_label: "Playbook / Handbook",
        path: AgentTools::RecordPaths.clarity_document_path(context, document),
        markdown: a_string_including("Run the weekly flow review.")
      )
    )
  end

  it "errors when path missing" do
    result = described_class.call(context: context)
    expect(result.ok?).to be(false)
    expect(result.error_code).to eq("validation_failed")
  end
end
