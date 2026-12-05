# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::SyncAlbumDocuments do
  let(:organization) { create(:organization) }
  let(:owner) { create(:teammate, :unassigned_employee, organization: organization) }
  let(:album) { create(:clarity_album, organization: organization, name: "Sales") }
  let(:owned) { create(:document, organization: organization, owner: owner, title: "Owned Doc") }
  let(:other) { create(:document, organization: organization, title: "Other Doc") }

  it "files and unfiles only publishable documents" do
    album.clarity_album_documents.create!(document: other)

    described_class.call(
      album: album,
      document_ids: [owned.id],
      publishable_ids: [owned.id]
    )

    expect(album.reload.documents).to include(owned, other)

    described_class.call(
      album: album,
      document_ids: [],
      publishable_ids: [owned.id]
    )

    expect(album.reload.documents).to include(other)
    expect(album.documents).not_to include(owned)
  end
end
