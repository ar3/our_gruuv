# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::BlockNote::RenderHtml do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }

  it "builds bn-structured HTML from stored BlockNote settings" do
    document = create(:document, organization: organization, owner: teammate, body: "temp")
    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [
        {
          "id" => "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
          "type" => "checkListItem",
          "props" => { "checked" => true },
          "content" => [{ "type" => "text", "text" => "Done item", "styles" => {} }],
          "children" => []
        }
      ].to_json
    )

    html = described_class.from_document(document.reload)
    expect(html).to include('data-content-type="checkListItem"')
    expect(html).to include("Done item")
    expect(html).to include('type="checkbox"')
  end

  it "renders iframe blocks" do
    document = create(:document, organization: organization, owner: teammate, body: "temp")
    ClarityLibrary::BlockNote::SyncBlocks.call(
      document: document,
      blocks_json: [
        {
          "id" => "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
          "type" => "iframe",
          "props" => { "url" => "/organizations/#{organization.to_param}/assignments/1?embed=1", "height" => 400 },
          "content" => [],
          "children" => []
        }
      ].to_json
    )

    html = described_class.from_document(document.reload)
    expect(html).to include('data-content-type="iframe"')
    expect(html).to include("<iframe")
    expect(html).to include("embed=1")
  end
end

