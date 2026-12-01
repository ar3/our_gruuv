# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::BlockNote::Serialize do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }

  it "round-trips BlockNote settings and upgrades legacy text rows" do
    document = create(:document, organization: organization, owner: teammate, body: "Old body")
    legacy = described_class.call(document)
    expect(legacy.first["type"]).to eq("paragraph")
    expect(legacy.first["content"].first["text"]).to eq("Old body")

    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [
        {
          "id" => document.blocks.first.uuid,
          "type" => "bulletListItem",
          "props" => {},
          "content" => [{ "type" => "text", "text" => "Step one", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )

    serialized = described_class.call(document.reload)
    expect(serialized.first["type"]).to eq("bulletListItem")
    expect(serialized.first["content"].first["text"]).to eq("Step one")
  end
end
