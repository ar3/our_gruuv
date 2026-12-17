# frozen_string_literal: true

require "rails_helper"

RSpec.describe RequiredAssignmentGaps do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:company_teammate, organization: organization) }
  let!(:employment_tenure) do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.month.ago)
  end
  let(:position) { employment_tenure.position }
  let(:assignment) { create(:assignment, company: organization, title: "Backend Development") }

  before do
    create(:position_assignment, position: position, assignment: assignment, assignment_type: "required")
  end

  it "lists uncovered required Assignments that are not held" do
    gaps = described_class.for(teammate: teammate, organization: organization)
    gaps.prune!

    expect(gaps.uncovered_assignments.map(&:id)).to eq([assignment.id])
  end

  it "hides a missing required Assignment while known-for-now is active" do
    create(:required_assignment_known_for_now,
      teammate: teammate,
      position: position,
      assignment: assignment,
      revisit_on: Date.current + 10.days)

    gaps = described_class.for(teammate: teammate, organization: organization)
    gaps.prune!

    expect(gaps.missing_assignments.map(&:id)).to eq([assignment.id])
    expect(gaps.uncovered_assignments).to be_empty
  end

  it "asks again after the revisit date" do
    record = create(:required_assignment_known_for_now,
      teammate: teammate,
      position: position,
      assignment: assignment,
      revisit_on: Date.current)
    record.update_column(:revisit_on, Date.current - 1.day)

    gaps = described_class.for(teammate: teammate, organization: organization)
    gaps.prune!

    expect(gaps.uncovered_assignments.map(&:id)).to eq([assignment.id])
  end

  it "clears known-for-now when the Assignment is held again" do
    record = create(:required_assignment_known_for_now,
      teammate: teammate,
      position: position,
      assignment: assignment)

    create(:assignment_tenure,
      teammate: teammate,
      assignment: assignment,
      started_at: Date.current,
      anticipated_energy_percentage: 20)

    expect(RequiredAssignmentKnownForNow.exists?(record.id)).to eq(false)
  end

  it "ends known-for-now records when the teammate changes Position" do
    record = create(:required_assignment_known_for_now,
      teammate: teammate,
      position: position,
      assignment: assignment)

    employment_tenure.update!(ended_at: Time.current)
    create(:employment_tenure,
      teammate: teammate,
      company: organization,
      started_at: Time.current)

    expect(RequiredAssignmentKnownForNow.exists?(record.id)).to eq(false)
  end

  it "writes one teammate-level date across missing required Assignments" do
    other = create(:assignment, company: organization, title: "On Call")
    create(:position_assignment, position: position, assignment: other, assignment_type: "required")
    existing = create(:required_assignment_known_for_now,
      teammate: teammate,
      position: position,
      assignment: assignment,
      revisit_on: Date.current + 5.days)
    revisit_on = Date.current + 40.days

    gaps = described_class.for(teammate: teammate, organization: organization)
    gaps.set_known_for_now_for_missing!(revisit_on: revisit_on, acknowledged_by: teammate)

    expect(existing.reload.revisit_on).to eq(revisit_on)
    expect(RequiredAssignmentKnownForNow.find_by(teammate: teammate, assignment: other).revisit_on).to eq(revisit_on)
    expect(gaps.uncovered_assignments).to be_empty
  end
end
