# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::FreshnessStatus do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }

  def build_doc(kind:, verified_at:)
    create(:document, organization: organization, owner: teammate, kind: kind, verified_at: verified_at, published_at: verified_at)
  end

  it "marks daily docs warning after 60 days without re-verify" do
    doc = build_doc(kind: "how_to", verified_at: 61.days.ago)
    expect(described_class.call(doc).status).to eq("warning")
  end

  it "marks daily docs needs_attention after 90 days" do
    doc = build_doc(kind: "how_to", verified_at: 91.days.ago)
    expect(described_class.call(doc).status).to eq("needs_attention")
  end

  it "does not let edits matter — only verified_at" do
    doc = build_doc(kind: "how_to", verified_at: 91.days.ago)
    doc.update_columns(updated_at: Time.current, title: "Touched")
    expect(described_class.call(doc.reload).status).to eq("needs_attention")
  end

  it "demotes one level when last 3 reactions are negative" do
    doc = build_doc(kind: "how_to", verified_at: Time.current)
    3.times do
      create(:document_reaction, document: doc, company_teammate: create(:teammate, :unassigned_employee, organization: organization),
                                 helpfulness: "cant_imagine_who", trustworthiness: "major_issues")
    end
    result = described_class.call(doc)
    expect(result.time_status).to eq("healthy")
    expect(result.reaction_demotion).to eq(true)
    expect(result.status).to eq("warning")
  end

  it "only warns dated kinds from time; needs_attention via reactions" do
    doc = build_doc(kind: "announcement", verified_at: 400.days.ago)
    expect(described_class.call(doc).status).to eq("warning")

    3.times do
      create(:document_reaction, document: doc, company_teammate: create(:teammate, :unassigned_employee, organization: organization),
                                 helpfulness: "cant_imagine_who", trustworthiness: "major_issues")
    end
    expect(described_class.call(doc.reload).status).to eq("needs_attention")
  end
end
