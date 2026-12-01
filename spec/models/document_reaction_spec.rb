# frozen_string_literal: true

require "rails_helper"

RSpec.describe DocumentReaction, type: :model do
  describe ".latest_by_document_for" do
    let(:organization) { create(:organization) }
    let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }
    let(:other) { create(:teammate, :unassigned_employee, organization: organization) }
    let(:doc_a) { create(:document, organization: organization, owner: teammate) }
    let(:doc_b) { create(:document, organization: organization, owner: teammate) }

    it "returns the newest reaction per document for that teammate" do
      create(:document_reaction, document: doc_a, company_teammate: teammate,
             helpfulness: "not_what_i_needed", trustworthiness: "unsure_or_minor",
             created_at: 2.days.ago)
      newest = create(:document_reaction, document: doc_a, company_teammate: teammate,
                      helpfulness: "helpful", trustworthiness: "fully_trustworthy",
                      created_at: 1.hour.ago)
      create(:document_reaction, document: doc_a, company_teammate: other,
             helpfulness: "cant_imagine_who", trustworthiness: "major_issues",
             created_at: Time.current)
      create(:document_reaction, document: doc_b, company_teammate: teammate,
             helpfulness: "helpful", trustworthiness: "fully_trustworthy")

      result = described_class.latest_by_document_for(
        company_teammate: teammate,
        document_ids: [doc_a.id, doc_b.id]
      )

      expect(result.keys).to contain_exactly(doc_a.id, doc_b.id)
      expect(result[doc_a.id]).to eq(newest)
      expect(result[doc_b.id].document_id).to eq(doc_b.id)
    end

    it "returns an empty hash when teammate or ids are blank" do
      expect(described_class.latest_by_document_for(company_teammate: nil, document_ids: [1])).to eq({})
      expect(described_class.latest_by_document_for(company_teammate: teammate, document_ids: [])).to eq({})
    end
  end
end
