# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckInsPerformance::RowsBuilder do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person, first_name: "Alex", last_name: "Rivera") }
  let(:teammate) do
    create(:company_teammate, :unassigned_employee, person: person, organization: company)
  end
  let(:aspiration) { create(:aspiration, company: company) }
  let(:assignment) { create(:assignment, company: company) }

  def create_eh_item(entity_type:, entity_id:, status:)
    EngagementHealthStatus.create!(
      teammate: teammate,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: entity_type,
      entity_id: entity_id,
      status: status,
      inputs: { "name" => entity_type },
      computed_at: Time.current
    )
  end

  it "computes values rating mix and overdue ii percentages" do
    create_eh_item(entity_type: "Aspiration", entity_id: aspiration.id, status: EngagementHealth::NEEDS_ATTENTION)
    other = create(:aspiration, company: company)
    create_eh_item(entity_type: "Aspiration", entity_id: other.id, status: EngagementHealth::HEALTHY)

    create(:aspiration_check_in, :finalized, teammate: teammate, aspiration: aspiration, official_rating: "exceeding")
    create(:aspiration_check_in, :finalized, teammate: teammate, aspiration: other, official_rating: "meeting")

    row = described_class.new(organization: company, teammates: [teammate]).call.first

    expect(row[:values][:pct]["exceeding"]).to eq(50.0)
    expect(row[:values][:pct]["meeting"]).to eq(50.0)
    expect(row[:values][:pct]["working_to_meet"]).to eq(0.0)
    # overdue ∧ exceeding / all = 1/2
    expect(row[:values][:overdue_pct]["exceeding"]).to eq(50.0)
    expect(row[:values][:overdue_pct]["meeting"]).to eq(0.0)
    expect(row[:values][:never_checked_in_count]).to eq(0)
  end

  it "counts never checked-in aspirations and assignment energy totals" do
    create_eh_item(entity_type: "Aspiration", entity_id: aspiration.id, status: EngagementHealth::HEALTHY)
    create_eh_item(entity_type: "Assignment", entity_id: assignment.id, status: EngagementHealth::WARNING)
    create(:assignment_tenure, teammate: teammate, assignment: assignment, anticipated_energy_percentage: 40, started_at: 1.month.ago)

    row = described_class.new(organization: company, teammates: [teammate]).call.first

    expect(row[:values][:never_checked_in_count]).to eq(1)
    expect(row[:assignment_energy_total]).to eq(40)
    expect(row[:assignment_count][:never_checked_in_count]).to eq(1)
    expect(row[:assignment_energy][:never_checked_in_energy_pct]).to eq(100.0)
  end

  it "includes position label, last check-in date, and overdue flag" do
    create_eh_item(entity_type: "Position", entity_id: 99, status: EngagementHealth::NEEDS_ATTENTION)
    tenure = create(:employment_tenure, teammate: teammate, company: company, started_at: 2.months.ago)
    create(
      :position_check_in,
      :closed,
      teammate: teammate,
      employment_tenure: tenure,
      official_rating: 3,
      official_check_in_completed_at: Time.zone.parse("2026-01-15")
    )

    row = described_class.new(organization: company, teammates: [teammate]).call.first

    expect(row[:position][:rating_label]).to include("Exceptional")
    expect(row[:position][:overdue]).to eq(true)
    expect(row[:position][:last_checked_in_on]).to eq(Date.new(2026, 1, 15))
    expect(row[:position][:never_checked_in]).to eq(false)
  end
end
