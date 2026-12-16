# frozen_string_literal: true

require "rails_helper"

RSpec.describe ObjectViewHistory::Catalog do
  let(:url_helpers) { Rails.application.routes.url_helpers }
  let(:organization) { create(:organization) }
  let(:assignment) { create(:assignment, company: organization, title: "On-call") }

  describe ".counted_visit?" do
    it "counts the object show page, including slug variants and query strings" do
      slug_url = "#{url_helpers.organization_assignment_path(organization, assignment)}?tab=notes"
      numeric_url = "/organizations/#{organization.id}/assignments/#{assignment.id}"

      expect(described_class.counted_visit?(slug_url, assignment, organization)).to be(true)
      expect(described_class.counted_visit?(numeric_url, assignment, organization)).to be(true)
    end

    it "does not count edit or index pages" do
      edit_url = url_helpers.edit_organization_assignment_path(organization, assignment)
      index_url = url_helpers.organization_assignments_path(organization)

      expect(described_class.counted_visit?(edit_url, assignment, organization)).to be(false)
      expect(described_class.counted_visit?(index_url, assignment, organization)).to be(false)
    end

    it "counts an observation public permalink" do
      observation = create(:observation, company: organization, privacy_level: :public_to_world)
      observation.publish!
      permalink = observation.decorate.permalink_path

      expect(described_class.counted_visit?(permalink, observation, organization)).to be(true)
    end
  end

  describe ".coverage_at" do
    it "uses last publish for documents" do
      teammate = create(:teammate, :unassigned_employee, organization: organization)
      document = create(:document, organization: organization, owner: teammate, published_at: 2.days.ago)

      expect(described_class.coverage_at(document)).to eq(document.published_at)
    end
  end
end
