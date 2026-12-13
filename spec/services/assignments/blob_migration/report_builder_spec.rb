# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assignments::BlobMigration::ReportBuilder do
  let(:organization) { create(:organization, :company, name: "CareerPlug") }
  let!(:assignment) do
    create(
      :assignment,
      company: organization,
      title: "Desk Ops",
      required_activities: "- Publish the weekly brief\n- We believe in kindness",
      handbook: "Always validate with data."
    )
  end

  it "builds a frozen report with outcomes and handbook sections" do
    allow(Llm::AssignmentBlobLineClassifier).to receive(:dispositions_for).and_return(
      "Publish the weekly brief" => "activity_or_output",
      "We believe in kindness" => "leftover"
    )

    report = described_class.call(organization: organization)

    expect(report["version"]).to eq(1)
    expect(report["organization"]).to include("id" => organization.id, "name" => "CareerPlug")
    row = report["assignments"].find { |item| item["assignment_id"] == assignment.id }
    expect(row["already_migrated"]).to eq(false)
    expect(row["outcomes_to_create"]).to contain_exactly(
      hash_including(
        "description" => "Publish the weekly brief",
        "outcome_type" => "activity_or_output"
      )
    )
    expect(row["handbook_doc"]).to include(
      "create" => true,
      "kind" => "playbook",
      "title" => "Desk Ops — Handbook (migrated)"
    )
    headings = row["handbook_doc"]["sections"].map { |section| section["heading"] }
    expect(headings).to eq(["Handbook", "From required activities"])
  end

  it "marks already-migrated assignments for skip" do
    create(
      :document,
      :linked_to_assignment,
      organization: organization,
      assignment: assignment,
      kind: "playbook",
      source_system: Assignments::BlobMigration::SOURCE_SYSTEM,
      source_id: Assignments::BlobMigration.source_id_for(assignment.id),
      title: "Existing migration doc"
    )

    report = described_class.call(organization: organization, classify: false)
    row = report["assignments"].find { |item| item["assignment_id"] == assignment.id }
    expect(row["already_migrated"]).to eq(true)
    expect(row["skip_reason"]).to eq("already_migrated")
    expect(row["outcomes_to_create"]).to eq([])
    expect(row["handbook_doc"]["create"]).to eq(false)
  end
end
