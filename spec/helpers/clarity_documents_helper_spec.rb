# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityDocumentsHelper, type: :helper do
  describe "#clarity_document_compact_react_popover_html" do
    let(:organization) { create(:organization) }
    let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }
    let(:document) do
      create(:document, organization: organization, owner: teammate, verified_at: 2.days.ago)
    end

    it "explains why reactions matter" do
      html = helper.clarity_document_compact_react_popover_html(document, latest_reaction_by_me: nil)
      expect(html).to include("React to this document")
      expect(html).to include("relevant, up-to-date, and trustworthy")
      expect(html).not_to include("Your last reaction:")
      expect(html).not_to include("Last edited:")
    end

    it "adds prior reaction and edit/verify context when the viewer has reacted" do
      reaction = create(:document_reaction, document: document, company_teammate: teammate,
                        helpfulness: "helpful", trustworthiness: "fully_trustworthy",
                        created_at: 1.day.ago)

      html = helper.clarity_document_compact_react_popover_html(document, latest_reaction_by_me: reaction)

      expect(html).to include("Your last reaction:")
      expect(html).to include("Helpful")
      expect(html).to include("Trustworthy")
      expect(html).to include("Last edited:")
      expect(html).to include("Last verified:")
    end
  end
end
