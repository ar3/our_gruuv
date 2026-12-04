# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::PublishDraft do
  let(:organization) { create(:organization) }
  let(:owner) { create(:teammate, :unassigned_employee, organization: organization) }
  let(:document) do
    create(:document, :with_text_block, organization: organization, owner: owner, title: "Published", body: "Old")
  end

  def block(id, text)
    {
      "id" => id,
      "type" => "paragraph",
      "props" => {},
      "content" => [{ "type" => "text", "text" => text, "styles" => {} }],
      "children" => []
    }
  end

  it "publishes a draft onto the document without recreating matching block rows" do
    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [block("ffffffff-ffff-ffff-ffff-ffffffffffff", "Old")].to_json
    )
    block_id = document.blocks.find_by!(uuid: "ffffffff-ffff-ffff-ffff-ffffffffffff").id

    draft = create(
      :document_draft,
      document: document,
      company_teammate: owner,
      title: "Updated title",
      blocks_json: [block("ffffffff-ffff-ffff-ffff-ffffffffffff", "New body")],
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
    expect(result.outcome).to be_present
    expect(result.outcome.accepted_count).to be >= 1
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

  it "applies only accepted field and block changes" do
    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [block("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "Old")].to_json
    )
    draft = create(
      :document_draft,
      document: document,
      company_teammate: owner,
      title: "Suggested title",
      blocks_json: [block("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "Suggested body")],
      rendered_html: "<p>Suggested body</p>",
      base_published_at: document.published_at
    )

    result = described_class.call(
      document: document,
      draft: draft,
      actor: owner,
      decisions: {
        "fields" => { "title" => "reject" },
        "blocks" => { "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" => "accept" }
      }
    )

    expect(result.ok).to eq(true)
    document.reload
    expect(document.title).to eq("Published")
    expect(document.blocks.map(&:content).join).to include("Suggested body")
    expect(result.outcome.field_decisions["title"]["decision"]).to eq("reject")
    expect(result.outcome.block_decisions.first["decision"]).to eq("accept")
  end

  it "leaves published unchanged when all changes are rejected" do
    original_title = document.title
    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [block("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "Old")].to_json
    )
    draft = create(
      :document_draft,
      document: document,
      company_teammate: owner,
      title: "Suggested title",
      blocks_json: [block("aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "Suggested body")],
      rendered_html: "<p>Suggested body</p>",
      base_published_at: document.published_at
    )

    result = described_class.call(
      document: document,
      draft: draft,
      actor: owner,
      decisions: {
        "fields" => { "title" => "reject" },
        "blocks" => { "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" => "reject" }
      }
    )

    expect(result.ok).to eq(true)
    document.reload
    expect(document.title).to eq(original_title)
    expect(document.blocks.map(&:content).join).to include("Old")
    expect(DocumentDraft.exists?(draft.id)).to eq(false)
    expect(result.outcome.rejected_count).to be >= 1
  end
end
