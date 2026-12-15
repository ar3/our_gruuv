# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::BlockNote::SyncBlocks do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }
  let(:document) { create(:document, organization: organization, owner: teammate, body: "Legacy") }

  it "replaces legacy text blocks with BlockNote paragraphs and headings" do
    payload = [
      {
        "id" => "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
        "type" => "heading",
        "props" => { "level" => 2 },
        "content" => [{ "type" => "text", "text" => "How to escalate", "styles" => {} }],
        "children" => []
      },
      {
        "id" => "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
        "type" => "paragraph",
        "props" => {},
        "content" => [{ "type" => "text", "text" => "Page the on-call.", "styles" => {} }],
        "children" => []
      }
    ]

    described_class.call(document: document, blocks_json: payload.to_json)

    document.reload
    expect(document.blocks.count).to eq(2)
    expect(document.blocks.map(&:block_type)).to eq(%w[heading paragraph])
    expect(document.blocks.first.content).to include("## How to escalate")
    expect(document.blocks.second.content).to include("Page the on-call.")
    expect(document.blocks.first.settings["bn"]["type"]).to eq("heading")
  end

  it "updates existing blocks by uuid instead of destroying them" do
    described_class.call(
      document: document,
      blocks_json: [
        {
          "id" => "cccccccc-cccc-cccc-cccc-cccccccccccc",
          "type" => "paragraph",
          "props" => {},
          "content" => [{ "type" => "text", "text" => "First", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )
    block = document.blocks.find_by!(uuid: "cccccccc-cccc-cccc-cccc-cccccccccccc")
    block_id = block.id

    described_class.call(
      document: document,
      blocks_json: [
        {
          "id" => "cccccccc-cccc-cccc-cccc-cccccccccccc",
          "type" => "paragraph",
          "props" => {},
          "content" => [{ "type" => "text", "text" => "Second", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )

    expect(document.blocks.find_by!(uuid: "cccccccc-cccc-cccc-cccc-cccccccccccc").id).to eq(block_id)
    expect(document.blocks.first.content).to include("Second")
  end

  it "accepts toggleListItem blocks from the editor schema" do
    described_class.call(
      document: document,
      blocks_json: [
        {
          "id" => "ffffffff-ffff-ffff-ffff-ffffffffffff",
          "type" => "toggleListItem",
          "props" => {},
          "content" => [{ "type" => "text", "text" => "Toggle me", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )

    document.reload
    expect(document.blocks.map(&:block_type)).to eq(%w[toggleListItem])
    expect(document.blocks.first).to be_valid
    expect(document.blocks.first.content).to include("Toggle me")
  end

  it "soft-discards blocks removed from the payload" do
    described_class.call(
      document: document,
      blocks_json: [
        {
          "id" => "dddddddd-dddd-dddd-dddd-dddddddddddd",
          "type" => "paragraph",
          "content" => [{ "type" => "text", "text" => "Keep", "styles" => {} }],
          "children" => []
        },
        {
          "id" => "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee",
          "type" => "paragraph",
          "content" => [{ "type" => "text", "text" => "Drop", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )

    described_class.call(
      document: document,
      blocks_json: [
        {
          "id" => "dddddddd-dddd-dddd-dddd-dddddddddddd",
          "type" => "paragraph",
          "content" => [{ "type" => "text", "text" => "Keep", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )

    expect(document.blocks.map(&:uuid)).to eq(["dddddddd-dddd-dddd-dddd-dddddddddddd"])
    discarded = document.all_blocks.find_by!(uuid: "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee")
    expect(discarded.discarded_at).to be_present
  end
end
