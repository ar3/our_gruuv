# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityAlbum, type: :model do
  let(:organization) { create(:organization) }

  it "nests under a parent in the same organization" do
    parent = create(:clarity_album, organization: organization, name: "Parent")
    child = build(:clarity_album, organization: organization, name: "Child", parent_album: parent)

    expect(child).to be_valid
    expect(child.display_name).to eq("Parent > Child")
  end

  it "blocks archive while documents or children remain" do
    album = create(:clarity_album, organization: organization)
    child = create(:clarity_album, organization: organization, parent_album: album)
    expect(album.archive_blocked?).to be(true)

    child.archive!
    expect(album.reload.archive_blocked?).to be(false)

    document = create(:document, organization: organization)
    album.clarity_album_documents.create!(document: document)
    expect(album.archive_blocked?).to be(true)
  end
end
