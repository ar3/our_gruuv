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
end
