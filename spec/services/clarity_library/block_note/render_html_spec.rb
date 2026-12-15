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

  it "renders toggle headings as collapsed details/summary" do
    html = described_class.from_blocks([
      {
        "id" => "cccccccc-cccc-cccc-cccc-cccccccccccc",
        "type" => "heading",
        "props" => { "level" => 1, "isToggleable" => true },
        "content" => [{ "type" => "text", "text" => "Toggle me", "styles" => {} }],
        "children" => [
          {
            "id" => "dddddddd-dddd-dddd-dddd-dddddddddddd",
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Nested body", "styles" => {} }],
            "children" => []
          }
        ]
      }
    ])

    expect(html).to include('<details class="clarity-bn-toggle">')
    expect(html).to include('<summary class="clarity-bn-toggle__summary">')
    expect(html).to include("Toggle me")
    expect(html).to include("Nested body")
    expect(html).not_to match(/<details[^>]*\sopen[\s>]/i)
  end

  it "renders toggle list items as collapsed details/summary" do
    html = described_class.from_blocks([
      {
        "id" => "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee",
        "type" => "toggleListItem",
        "props" => {},
        "content" => [{ "type" => "text", "text" => "Toggle item", "styles" => {} }],
        "children" => [
          {
            "id" => "ffffffff-ffff-ffff-ffff-ffffffffffff",
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Item child", "styles" => {} }],
            "children" => []
          }
        ]
      }
    ])

    expect(html).to include('data-content-type="toggleListItem"')
    expect(html).to include('<details class="clarity-bn-toggle">')
    expect(html).to include("Toggle item")
    expect(html).to include("Item child")
    expect(html).not_to match(/<details[^>]*\sopen[\s>]/i)
  end
end

