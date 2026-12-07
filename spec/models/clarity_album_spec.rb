# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityAlbum, type: :model do
  let(:organization) { create(:organization) }

  it "rejects a second active album with the same name under the same parent, ignoring case" do
    create(:clarity_album, organization: organization, name: "HR Docs")
    duplicate = build(:clarity_album, organization: organization, name: " hr docs ")

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:name]).to be_present
  end

  it "allows the same album name under different parents" do
    product = create(:clarity_album, organization: organization, name: "Product")
    operations = create(:clarity_album, organization: organization, name: "Operations")
    create(:clarity_album, organization: organization, name: "HR Docs", parent_album: product)
    sibling = build(:clarity_album, organization: organization, name: "HR Docs", parent_album: operations)

    expect(sibling).to be_valid
  end

  it "frees an album name after archive" do
    album = create(:clarity_album, organization: organization, name: "HR Docs")
    album.archive!

    replacement = build(:clarity_album, organization: organization, name: "HR Docs")
    expect(replacement).to be_valid
  end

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
