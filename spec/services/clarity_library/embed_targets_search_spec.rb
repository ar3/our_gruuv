# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::EmbedTargetsSearch do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }

  it "returns embeddable OG assets with embed=1 URLs" do
    document = create(:document, organization: organization, owner: teammate, title: "Escalation Alpha Guide")
    assignment = create(:assignment, company: organization, title: "Escalation Alpha Desk")

    results = described_class.call(organization: organization, query: "Escalation Alpha")

    expect(results.map(&:type)).to include("document", "assignment")
    doc_hit = results.find { |row| row.type == "document" && row.id == document.id }
    assignment_hit = results.find { |row| row.type == "assignment" && row.id == assignment.id }

    expect(doc_hit.label).to eq("Escalation Alpha Guide")
    expect(doc_hit.url).to include("embed=1")
    expect(doc_hit.url).to include("clarity-library")
    expect(assignment_hit.url).to include("embed=1")
  end

  it "returns an empty list for blank or too-short queries" do
    expect(described_class.call(organization: organization, query: "  ")).to eq([])
    expect(described_class.call(organization: organization, query: "a")).to eq([])
  end
end
