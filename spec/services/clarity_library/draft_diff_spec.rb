# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::DraftDiff do
  let(:organization) { create(:organization) }
  let(:owner) { create(:teammate, :unassigned_employee, organization: organization) }
  let(:document) do
    create(:document, :with_text_block, organization: organization, owner: owner, title: "Published", body: "Hello")
  end

  it "marks changed fields and builds Diffy HTML for content" do
    draft = create(
      :document_draft,
      document: document,
      company_teammate: owner,
      title: "Draft title",
      kind: document.kind,
      owner_key: document.owner_key_value,
      blocks_json: [
        {
          "id" => "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
          "type" => "paragraph",
          "content" => [{ "type" => "text", "text" => "Hello world", "styles" => {} }],
          "children" => []
        }
      ]
    )

    diffs = described_class.call(document: document, draft: draft)
    title = diffs.find { |row| row.key == :title }
    body = diffs.find { |row| row.key == :body }

    expect(title.changed).to eq(true)
    expect(title.after).to eq("Draft title")
    expect(body.changed).to eq(true)
    expect(body.html).to include("diff")
  end
end
