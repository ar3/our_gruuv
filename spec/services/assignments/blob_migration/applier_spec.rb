# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assignments::BlobMigration::Applier do
  let(:organization) { create(:organization, :company, name: "CareerPlug") }
  let!(:maap_admin) do
    create(:teammate, :unassigned_employee, organization: organization, can_manage_maap: true)
  end
  let!(:assignment) do
    create(
      :assignment,
      company: organization,
      title: "Desk Ops",
      required_activities: "Publish the weekly brief",
      handbook: "Always validate with data."
    )
  end

  def report_for(assignment, already_migrated: false)
    {
      "version" => 1,
      "organization" => { "id" => organization.id, "name" => organization.name },
      "assignments" => [
        {
          "assignment_id" => assignment.id,
          "title" => assignment.title,
          "source_id" => Assignments::BlobMigration.source_id_for(assignment.id),
          "already_migrated" => already_migrated,
          "outcomes_to_create" => [
            {
              "description" => "Publish the weekly brief",
              "outcome_type" => "activity_or_output",
              "source_line" => "Publish the weekly brief"
            }
          ],
          "handbook_doc" => {
            "create" => true,
            "title" => "Desk Ops — Handbook (migrated)",
            "kind" => "playbook",
            "sections" => [
              { "heading" => "Handbook", "body" => "Always validate with data." },
              { "heading" => "From required activities", "body" => "- We believe in kindness" }
            ]
          }
        }
      ]
    }
  end

  it "creates outcomes and a live org-wide playbook linked to the assignment" do
    result = described_class.call(report: report_for(assignment), organization: organization)

    expect(result.errors).to be_empty, -> { result.errors.inspect }
    expect(result.applied.size).to eq(1), -> { result.inspect }
    expect(assignment.assignment_outcomes.reload.pluck(:description, :outcome_type)).to include(
      ["Publish the weekly brief", "activity_or_output"]
    )

    document = Assignments::BlobMigration.migrated_document_for(organization, assignment.id)
    expect(document).to be_present
    expect(document.kind).to eq("playbook")
    expect(document.owner).to eq(maap_admin)
    expect(document.viewer_type).to eq("Organization")
    expect(document.viewer_id).to eq(organization.id)
    expect(document.source_system).to eq(Assignments::BlobMigration::SOURCE_SYSTEM)
    expect(document.document_links.where(linkable: assignment)).to exist
    expect(document.blocks.map(&:content).join("\n")).to include("Always validate with data.")
    expect(document.blocks.map(&:content).join("\n")).to include("We believe in kindness")

    # Blobs untouched
    assignment.reload
    expect(assignment.handbook).to eq("Always validate with data.")
    expect(assignment.required_activities).to eq("Publish the weekly brief")
  end

  it "skips already-migrated assignments on re-apply" do
    described_class.call(report: report_for(assignment), organization: organization)
    outcome_count = assignment.assignment_outcomes.count

    result = described_class.call(report: report_for(assignment), organization: organization)

    expect(result.applied).to be_empty
    expect(result.skipped.size).to eq(1)
    expect(result.skipped.first[:reason]).to eq("already_migrated")
    expect(assignment.assignment_outcomes.count).to eq(outcome_count)
    expect(
      Document.unarchived.for_organization(organization).where(
        source_system: Assignments::BlobMigration::SOURCE_SYSTEM
      ).count
    ).to eq(1)
  end
end
