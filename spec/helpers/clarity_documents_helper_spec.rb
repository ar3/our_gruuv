# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityDocumentsHelper, type: :helper do
  describe "#clarity_library_view_style_label" do
    it "labels the default Quick View style" do
      allow(helper).to receive(:clarity_album_label).and_return("Album")
      expect(helper.clarity_library_view_style_label("quick_view")).to eq("Quick View")
      expect(helper.clarity_library_view_style_label("list")).to eq("List")
    end
  end

  describe "#clarity_album_document_count_label" do
    it "shows direct only when total matches" do
      expect(helper.clarity_album_document_count_label(3)).to eq("(3)")
      expect(helper.clarity_album_document_count_label(2, 2)).to eq("(2)")
    end

    it "shows direct/total when nested folders add objects" do
      expect(helper.clarity_album_document_count_label(1, 4)).to eq("(1/4)")
      expect(helper.clarity_album_document_count_label(0, 2)).to eq("(0/2)")
    end
  end

  describe "#clarity_reader_block_html" do
    it "extracts the published BlockNote HTML for one block" do
      document = create(:document, :with_text_block, body: "Keep this paragraph.")
      block = document.blocks.first

      html = helper.clarity_reader_block_html(document, block)

      expect(html).to include("Keep this paragraph.")
    end
  end

  describe "#clarity_document_owner_path" do
    it "points a teammate owner at that teammate's show page" do
      organization = create(:organization)
      teammate = create(:teammate, :unassigned_employee, organization: organization)
      document = create(:document, organization: organization, owner: teammate)

      expect(helper.clarity_document_owner_path(organization, document)).to eq(
        helper.organization_company_teammate_path(organization, teammate)
      )
    end

    it "points a team owner at that team's show page" do
      organization = create(:organization)
      team = create(:team, company: organization)
      document = create(:document, organization: organization, owner: team)

      expect(helper.clarity_document_owner_path(organization, document)).to eq(
        helper.organization_team_path(organization, team)
      )
    end
  end

  describe "#clarity_block_commentable?" do
    it "allows comments on a filled paragraph" do
      document = create(:document, :with_text_block, body: "Keep this paragraph.")
      expect(helper.clarity_block_commentable?(document.blocks.first)).to eq(true)
    end

    it "skips comments on an empty paragraph" do
      document = create(:document, organization: create(:organization))
      ClarityLibrary::BlockNote::SyncBlocks.call(
        document: document,
        blocks_json: [
          {
            "id" => "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
            "type" => "paragraph",
            "props" => {},
            "content" => [],
            "children" => []
          }
        ]
      )

      expect(helper.clarity_block_commentable?(document.blocks.first)).to eq(false)
    end
  end

  describe "#sanitize_clarity_block_note_html" do

    it "strips editor-only embed chrome and legacy Edit embed text" do
      html = <<~HTML
        <div class="bn-block-group">
          <div class="bn-block-content" data-content-type="iframe">
            <div data-clarity-editor-chrome="true"><button type="button">Edit embed</button></div>
            <div>Edit embed</div>
            <iframe src="/organizations/1/assignments/2?embed=1" title="Embedded content"></iframe>
          </div>
        </div>
      HTML

      cleaned = helper.sanitize_clarity_block_note_html(html)

      expect(cleaned).to include("<iframe")
      expect(cleaned).to include("embed=1")
      expect(cleaned).not_to include("Edit embed")
      expect(cleaned).not_to include("data-clarity-editor-chrome")
      expect(cleaned).not_to include("<button")
    end

    it "converts BlockNote toggle wrappers into collapsed details/summary" do
      html = <<~HTML
        <div class="bn-block-group" data-node-type="blockGroup">
          <div class="bn-block-outer" data-node-type="blockOuter" data-id="toggle-1">
            <div class="bn-block" data-node-type="blockContainer" data-id="toggle-1">
              <div class="bn-toggle-wrapper bn-toggle-frame" data-show-children="true">
                <button type="button" class="bn-toggle-button" aria-expanded="true">chevron</button>
                <div class="bn-toggle-slot">
                  <div class="bn-block-content" data-content-type="heading" data-level="1">
                    <h1 class="bn-inline-content">Toggle heading</h1>
                  </div>
                  <div class="bn-block-group" data-node-type="blockGroup">
                    <div class="bn-block-outer" data-id="child-1">
                      <div class="bn-block-content" data-content-type="paragraph">
                        <p class="bn-inline-content">Hidden until opened</p>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      HTML

      cleaned = helper.sanitize_clarity_block_note_html(html)

      expect(cleaned).to include('<details class="clarity-bn-toggle">')
      expect(cleaned).to include('<summary class="clarity-bn-toggle__summary">')
      expect(cleaned).to include("Toggle heading")
      expect(cleaned).to include("Hidden until opened")
      expect(cleaned).not_to include("bn-toggle-wrapper")
      expect(cleaned).not_to include("<button")
      expect(cleaned).not_to match(/<details[^>]*\sopen[\s>]/i)
    end

    it "forces existing details toggles closed for each visit" do
      html = <<~HTML
        <details open>
          <summary><h2>Already open</h2></summary>
          <p>Body</p>
        </details>
      HTML

      cleaned = helper.sanitize_clarity_block_note_html(html)

      expect(cleaned).to include('class="clarity-bn-toggle"')
      expect(cleaned).to include("clarity-bn-toggle__summary")
      expect(cleaned).not_to match(/<details[^>]*\sopen[\s>]/i)
    end

    it "strips empty paragraph caret leftovers between toggles" do
      html = <<~HTML
        <div class="bn-block-group">
          <div class="bn-block-outer" data-id="t1">
            <div class="bn-block">
              <details class="clarity-bn-toggle">
                <summary class="clarity-bn-toggle__summary">
                  <div class="bn-block-content" data-content-type="toggleListItem">
                    <p class="bn-inline-content">First</p>
                  </div>
                </summary>
              </details>
            </div>
          </div>
          <div class="bn-block-outer" data-id="empty">
            <div class="bn-block">
              <div class="bn-block-content" data-content-type="paragraph">
                <p class="bn-inline-content"><span class="ProseMirror-trailingBreak"></span></p>
              </div>
            </div>
          </div>
          <div class="bn-block-outer" data-id="t2">
            <div class="bn-block">
              <details class="clarity-bn-toggle">
                <summary class="clarity-bn-toggle__summary">
                  <div class="bn-block-content" data-content-type="toggleListItem">
                    <p class="bn-inline-content">Second</p>
                  </div>
                </summary>
              </details>
            </div>
          </div>
        </div>
      HTML

      cleaned = helper.sanitize_clarity_block_note_html(html)

      expect(cleaned).to include("First")
      expect(cleaned).to include("Second")
      expect(cleaned).not_to include('data-id="empty"')
      expect(cleaned).not_to include("ProseMirror-trailingBreak")
    end
  end

  describe "#clarity_document_compact_react_popover_html" do
    let(:organization) { create(:organization) }
    let(:teammate) { create(:teammate, :unassigned_employee, organization: organization) }
    let(:document) do
      create(:document, organization: organization, owner: teammate, verified_at: 2.days.ago)
    end

    it "explains why reactions matter" do
      html = helper.clarity_document_compact_react_popover_html(document, latest_reaction_by_me: nil)
      expect(html).to include("React to this document")
      expect(html).to include("relevant, up-to-date, and trustworthy")
      expect(html).not_to include("Your last reaction:")
      expect(html).not_to include("Last edited:")
    end

    it "adds prior reaction and edit/verify context when the viewer has reacted" do
      reaction = create(:document_reaction, document: document, company_teammate: teammate,
                        helpfulness: "helpful", trustworthiness: "fully_trustworthy",
                        created_at: 1.day.ago)

      html = helper.clarity_document_compact_react_popover_html(document, latest_reaction_by_me: reaction)

      expect(html).to include("Your last reaction:")
      expect(html).to include("Helpful")
      expect(html).to include("Trustworthy")
      expect(html).to include("Last edited:")
      expect(html).to include("Last verified:")
    end
  end
end
