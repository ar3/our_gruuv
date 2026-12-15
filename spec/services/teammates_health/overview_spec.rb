# frozen_string_literal: true

require "rails_helper"

RSpec.describe TeammatesHealth::Overview do
  let(:organization) { create(:organization, :company) }
  let(:department) { create(:department, company: organization, name: "Engineering") }

  def create_employed_teammate(person: nil)
    person ||= create(:person)
    teammate = create(:teammate, person: person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
    create(:employment_tenure, company_teammate: teammate, company: organization, started_at: 1.month.ago, ended_at: nil)
    teammate
  end

  def assign_department(teammate, department)
    tenure = teammate.employment_tenures.where(ended_at: nil).first!
    tenure.position.title.update!(department: department)
  end

  def create_category_rollup(teammate, category, status)
    EngagementHealthStatus.create!(
      teammate: teammate,
      organization: organization,
      level: "category",
      category: category,
      status: status,
      entity_type: nil,
      entity_id: nil,
      computed_at: Time.current
    )
  end

  it "includes every employed teammate and a No department row" do
    with_dept = create_employed_teammate
    assign_department(with_dept, department)
    create_category_rollup(with_dept, EngagementHealth::CATEGORY_OGO_GIVEN, EngagementHealth::HEALTHY)

    unassigned = create_employed_teammate
    create_category_rollup(unassigned, EngagementHealth::CATEGORY_OGO_GIVEN, EngagementHealth::NEEDS_ATTENTION)

    # Employed with no tenure still counts in the org-wide rollup.
    create(
      :teammate,
      person: create(:person),
      organization: organization,
      first_employed_at: 1.month.ago,
      last_terminated_at: nil
    )

    result = described_class.call(organization: organization)

    expect(result.teammate_count).to eq(3)
    expect(result.department_count).to eq(1)
    labels = result.department_rows.map(&:label)
    expect(labels).to include("Engineering", "No department")

    eng = result.department_rows.find { |r| r.label == "Engineering" }
    ogo = eng.categories.find { |c| c.category == EngagementHealth::CATEGORY_OGO_GIVEN }
    expect(ogo.healthy_count).to eq(1)
    expect(ogo.healthy_pct).to eq(100)

    none = result.department_rows.find { |r| r.label == "No department" }
    expect(none.teammate_count).to eq(2)
    none_ogo = none.categories.find { |c| c.category == EngagementHealth::CATEGORY_OGO_GIVEN }
    expect(none_ogo.needs_attention_count).to eq(1)
    expect(none_ogo.missing_count).to eq(1)
    expect(none_ogo.healthy_pct).to eq(0)
  end
end
