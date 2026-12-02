# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::PublishDraft do
  let(:organization) { create(:organization) }
  let(:owner) { create(:teammate, :unassigned_employee, organization: organization) }
  let(:document) do
    create(:document, :with_text_block, organization: organization, owner: owner, title: "Published", body: "Old")
  end

  it "publishes a draft onto the document without recreating matching block rows" do
    described_class # warm
    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [
        {
          "id" => "ffffffff-ffff-ffff-ffff-ffffffffffff",
          "type" => "paragraph",
          "content" => [{ "type" => "text", "text" => "Old", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )
    block_id = document.blocks.find_by!(uuid: "ffffffff-ffff-ffff-ffff-ffffffffffff").id

    draft = create(
      :document_draft,
      document: document,
      company_teammate: owner,
      title: "Updated title",
      blocks_json: [
        {
          "id" => "ffffffff-ffff-ffff-ffff-ffffffffffff",
          "type" => "paragraph",
          "content" => [{ "type" => "text", "text" => "New body", "styles" => {} }],
          "children" => []
        }
      ],
      rendered_html: "<p>New body</p>",
      base_published_at: document.published_at
    )

    result = described_class.call(document: document, draft: draft, actor: owner, reverify: true)

    expect(result.ok).to eq(true)
    document.reload
    expect(document.title).to eq("Updated title")
    expect(document.blocks.first.content).to include("New body")
    expect(document.blocks.first.id).to eq(block_id)
    expect(document.verified_at).to be_within(2.seconds).of(Time.current)
    expect(DocumentDraft.exists?(draft.id)).to eq(false)
  end

  it "flags a conflict when published_at moved since the draft base" do
    draft = create(
      :document_draft,
      document: document,
      company_teammate: owner,
      base_published_at: 1.hour.ago
    )
    document.update_columns(published_at: Time.current)

    result = described_class.call(document: document, draft: draft, actor: owner)

    expect(result.ok).to eq(false)
    expect(result.conflict).to eq(true)
    expect(DocumentDraft.exists?(draft.id)).to eq(true)
  end
end
