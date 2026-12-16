# frozen_string_literal: true

require "rails_helper"

RSpec.describe ObjectViewHistory::Query do
  let(:url_helpers) { Rails.application.routes.url_helpers }
  let(:organization) { create(:organization) }
  let(:viewer_person) { create(:person, first_name: "Amy", last_name: "Chen") }
  let(:earlier_person) { create(:person, first_name: "Jordan", last_name: "Patel") }
  let(:never_person) { create(:person, first_name: "Riley", last_name: "Ng") }
  let!(:viewer) { create(:teammate, :unassigned_employee, person: viewer_person, organization: organization) }
  let!(:earlier) { create(:teammate, :unassigned_employee, person: earlier_person, organization: organization) }
  let!(:never) { create(:teammate, :unassigned_employee, person: never_person, organization: organization) }
  let(:assignment) { create(:assignment, company: organization, title: "Support") }

  it "splits current viewers, earlier viewers, and never-viewed employed teammates" do
    assignment.update!(title: "Support desk")
    coverage_at = ObjectViewHistory::Catalog.coverage_at(assignment)

    create(
      :page_visit,
      person: viewer_person,
      url: url_helpers.organization_assignment_path(organization, assignment),
      visited_at: coverage_at + 1.minute,
      visit_count: 3
    )
    create(
      :page_visit,
      person: earlier_person,
      url: "#{url_helpers.organization_assignment_path(organization, assignment)}?from=search",
      visited_at: coverage_at - 1.day,
      visit_count: 2
    )

    result = described_class.call(record: assignment, organization: organization)

    expect(result.current_viewers.map { |row| row.person }).to eq([ viewer_person ])
    expect(result.current_viewers.first.visit_count).to eq(3)
    expect(result.all_viewers.map { |row| row.person }).to contain_exactly(viewer_person, earlier_person)
    expect(result.never_viewed.map(&:person)).to include(never_person)
    expect(result.never_viewed.map(&:person)).not_to include(viewer_person, earlier_person)
    expect(result.viewed_earlier.map(&:person)).to eq([ earlier_person ])
  end
end
