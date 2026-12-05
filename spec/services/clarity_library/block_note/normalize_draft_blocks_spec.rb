# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::BlockNote::NormalizeDraftBlocks do
  it "keeps existing block ids and fills missing ones" do
    blocks = described_class.call([
      { "id" => "keep-me", "type" => "heading", "props" => { "level" => 2 }, "content" => [{ "type" => "text", "text" => "Hello", "styles" => {} }] },
      { "type" => "paragraph", "content" => [] }
    ])

    expect(blocks.first["id"]).to eq("keep-me")
    expect(blocks.second["id"]).to be_present
    expect(blocks.second["type"]).to eq("paragraph")
  end

  it "rejects markdown strings" do
    expect { described_class.call("# just markdown") }.to raise_error(ArgumentError, /BlockNote JSON/)
  end
end
