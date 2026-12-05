# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::TeammateDocumentLists do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }
  let(:other) { create(:teammate, :unassigned_employee, organization: organization) }

  it "splits owned and linked docs and counts hidden ones" do
    owned = create(:document, organization: organization, owner: teammate, title: "Owned Profile")
    hidden_owned = create(:document, :owner_only, organization: organization, owner: other, title: "Hidden Owned")
    hidden_owned.update!(owner: teammate, owner_type: "CompanyTeammate", owner_id: teammate.id)
    linked = create(:document, organization: organization, owner: other, title: "Linked How-to")
    hidden_linked = create(:document, :owner_only, organization: organization, owner: other, title: "Hidden Linked")
    linked.document_links.create!(linkable: teammate)
    hidden_linked.document_links.create!(linkable: teammate)

    result = described_class.call(
      teammate: teammate,
      visible: ->(document) { !document.owner_only_visibility? }
    )

    expect(result.owned_documents).to contain_exactly(owned)
    expect(result.linked_documents).to contain_exactly(linked)
    expect(result.restricted_owned_count).to eq(1)
    expect(result.restricted_linked_count).to eq(1)
  end
end
