# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AgentTools Clarity documents", type: :service do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, :assigned_employee, person: person, organization: organization) }
  let(:other_teammate) { create(:teammate, :assigned_employee, organization: organization) }
  let(:context) do
    AgentTools::Context.new(
      organization: organization,
      person: person,
      company_teammate: teammate
    )
  end
  let!(:visible_document) do
    create(
      :document,
      :with_text_block,
      organization: organization,
      owner: teammate,
      title: "Visible MCP Clarity Doc",
      body: "Published MCP body"
    )
  end
  let!(:restricted_document) do
    create(
      :document,
      :owner_only,
      :with_text_block,
      organization: organization,
      owner: other_teammate,
      title: "Restricted MCP Clarity Doc",
      body: "Secret MCP body"
    )
  end

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: other_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
  end

  def path_for(document)
    AgentTools::RecordPaths.clarity_document_path(context, document)
  end

  describe AgentTools::ListClarityDocuments do
    it "lists viewable docs and hides restricted docs" do
      result = described_class.call(context: context)
      titles = result.data[:documents].map { |row| row[:title] }

      expect(result.ok?).to be(true)
      expect(titles).to include("Visible MCP Clarity Doc")
      expect(titles).not_to include("Restricted MCP Clarity Doc")
    end
  end

  describe AgentTools::GetClarityDocument do
    it "returns published markdown, blocks, and the caller's own dirty draft" do
      block_id = visible_document.block_note_initial_content.first["id"]
      create(
        :document_draft,
        document: visible_document,
        company_teammate: teammate,
        title: "Draft title",
        blocks_json: [
          {
            "id" => block_id,
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Draft only body", "styles" => {} }],
            "children" => []
          }
        ]
      )
      create(
        :document_draft,
        document: visible_document,
        company_teammate: other_teammate,
        title: "Someone else's draft"
      )

      result = described_class.call(context: context, path: path_for(visible_document))
      document = result.data[:document]

      expect(result.ok?).to be(true)
      expect(document[:markdown]).to include("Published MCP body")
      expect(document[:blocks].first[:id]).to eq(block_id)
      expect(document[:draft][:title]).to eq("Draft title")
      expect(document[:draft][:markdown]).to include("Draft only body")
      expect(document[:draft][:title]).not_to eq("Someone else's draft")
    end

    it "does not return a restricted document" do
      result = described_class.call(context: context, path: path_for(restricted_document))
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("not_authorized")
    end
  end

  describe AgentTools::CreateDraftClarityDocument do
    it "creates a live owner-only doc and stores optional BlockNote body on the draft" do
      result = described_class.call(
        context: context,
        title: "MCP created doc",
        blocks: [
          {
            "id" => "new-block",
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Draft body from MCP", "styles" => {} }],
            "children" => []
          }
        ]
      )

      expect(result.ok?).to be(true)
      document = Document.find_by!(title: "MCP created doc")
      expect(document.owner_only_visibility?).to be(true)
      expect(document.to_markdown).not_to include("Draft body from MCP")
      draft = document.document_drafts.find_by!(company_teammate: teammate)
      expect(draft.dirty?).to be(true)
      expect(ClarityLibrary::BlockNote::Markdown.from_blocks(draft.blocks_array)).to include("Draft body from MCP")
    end

    it "rejects viewer changes on create" do
      result = described_class.call(context: context, title: "Nope", viewer_key: Document::VIEWER_PUBLIC_KEY)
      expect(result.ok?).to be(false)
      expect(result.error).to include("viewer cannot be set on create")
    end

    it "stores source identity and reuses a viewable unarchived source match" do
      first = described_class.call(
        context: context,
        title: "Imported card",
        source_system: "Guru",
        source_id: "card-9",
        source_url: "https://app.getguru.com/card/card-9"
      )
      expect(first.ok?).to be(true)
      expect(first.data[:reused]).to be(false)

      second = described_class.call(
        context: context,
        title: "Imported card again",
        source_system: "guru",
        source_id: "card-9"
      )
      expect(second.ok?).to be(true)
      expect(second.data[:reused]).to be(true)
      expect(second.data[:path]).to eq(first.data[:path])
      expect(Document.unarchived.where(source_id: "card-9").count).to eq(1)
      expect(Document.find_by!(source_id: "card-9").title).to eq("Imported card")
    end

    it "does not leak a hidden source match on reuse" do
      hidden = create(
        :document,
        :owner_only,
        organization: organization,
        owner: other_teammate,
        title: "Secret Guru Card",
        source_system: "guru",
        source_id: "secret-1"
      )

      result = described_class.call(
        context: context,
        title: "Attempted copy",
        source_system: "guru",
        source_id: "secret-1"
      )

      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("source_claimed")
      expect(result.error).to include("already claimed")
      expect(result.error).not_to include("Secret Guru Card")
      expect(result.data).to be_nil
      expect(Document.unarchived.where(source_id: "secret-1")).to eq([hidden])
    end

    it "creates a new document when the matching source is archived" do
      archived = create(
        :document,
        organization: organization,
        owner: teammate,
        title: "Old import",
        source_system: "guru",
        source_id: "card-old"
      )
      archived.archive!

      result = described_class.call(
        context: context,
        title: "New import",
        source_system: "guru",
        source_id: "card-old"
      )
      expect(result.ok?).to be(true)
      expect(result.data[:reused]).to be(false)
      expect(Document.unarchived.where(source_id: "card-old").count).to eq(1)
    end
  end

  describe AgentTools::FindClarityDocumentMatches do
    it "returns a viewable source match and a draft title near-duplicate" do
      visible_document.update!(source_system: "guru", source_id: "card-visible", source_url: "https://guru.example/card-visible")
      create(
        :document_draft,
        document: visible_document,
        company_teammate: teammate,
        title: "Drafted onboarding SOP",
        blocks_json: visible_document.block_note_initial_content
      )

      source_result = described_class.call(context: context, source_system: "guru", source_id: "card-visible")
      expect(source_result.ok?).to be(true)
      expect(source_result.data[:matches].map { |row| row[:path] }).to include(path_for(visible_document))
      expect(source_result.data[:matches].first[:reasons]).to include("source_id")

      title_result = described_class.call(context: context, title: "Drafted onboarding SOP")
      expect(title_result.data[:matches].map { |row| row[:title] }).to include("Visible MCP Clarity Doc")
    end

    it "warns on a hidden source match without title, path, or content" do
      create(
        :document,
        :owner_only,
        :with_text_block,
        organization: organization,
        owner: other_teammate,
        title: "Hidden payroll card",
        body: "Secret payroll steps",
        source_system: "guru",
        source_id: "hidden-2"
      )

      result = described_class.call(context: context, source_system: "guru", source_id: "hidden-2")
      payload = result.data.to_s

      expect(result.ok?).to be(true)
      expect(result.data[:matches]).to eq([])
      expect(result.data[:source_claimed_inaccessible]).to be(true)
      expect(result.data[:warning]).to include("already claimed")
      expect(payload).not_to include("Hidden payroll card")
      expect(payload).not_to include("Secret payroll steps")
      expect(payload).not_to include("clarity-library")
    end

    it "does not return hidden docs as title or body near-duplicates" do
      result = described_class.call(context: context, title: "Restricted MCP Clarity Doc", body: "Secret MCP body")
      expect(result.data[:matches]).to eq([])
    end
  end

  describe AgentTools::UpdateClarityDocumentDraft do
    it "autosaves BlockNote blocks without changing published content" do
      published_ids = visible_document.block_note_initial_content.map { |block| block["id"] }
      result = described_class.call(
        context: context,
        path: path_for(visible_document),
        title: "Drafted MCP title",
        viewer_key: Document::VIEWER_PUBLIC_KEY,
        blocks: [
          {
            "id" => published_ids.first,
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Edited in draft", "styles" => {} }],
            "children" => []
          }
        ]
      )

      expect(result.ok?).to be(true)
      visible_document.reload
      expect(visible_document.title).to eq("Visible MCP Clarity Doc")
      expect(visible_document.to_markdown).to include("Published MCP body")
      expect(visible_document.viewer_public?).to be(false)
      draft = visible_document.document_drafts.find_by!(company_teammate: teammate)
      expect(draft.title).to eq("Drafted MCP title")
      expect(draft.viewer_key).to eq(Document::VIEWER_PUBLIC_KEY)
      expect(draft.blocks_array.first["id"]).to eq(published_ids.first)
    end

    it "rejects markdown body writes" do
      result = described_class.call(
        context: context,
        path: path_for(visible_document),
        blocks: "# markdown body"
      )
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("validation_failed")
    end
  end

  describe AgentTools::AddClarityDocumentLink do
    it "adds a see-both link and does not remove existing links" do
      assignment = create(:assignment, company: organization, title: "MCP Link Assignment")
      existing = create(:assignment, company: organization, title: "Already linked")
      visible_document.document_links.create!(linkable: existing)

      result = described_class.call(
        context: context,
        path: path_for(visible_document),
        link_path: AgentTools::RecordPaths.assignment_path(context, assignment)
      )

      expect(result.ok?).to be(true)
      expect(visible_document.reload.linked_assignments).to include(assignment, existing)
    end
  end

  describe AgentTools::ArchiveClarityDocument do
    it "archives a document the caller can update and hides it from list/get" do
      result = described_class.call(
        context: context,
        path: path_for(visible_document),
        archived: true
      )

      expect(result.ok?).to be(true)
      expect(result.data[:archived]).to be(true)
      expect(visible_document.reload).to be_archived

      listed = AgentTools::ListClarityDocuments.call(context: context)
      expect(listed.data[:documents].map { |row| row[:title] }).not_to include("Visible MCP Clarity Doc")

      got = AgentTools::GetClarityDocument.call(context: context, path: path_for(visible_document))
      expect(got.ok?).to be(false)
      expect(got.error_code).to eq("not_found")
    end

    it "unarchives an archived document" do
      visible_document.archive!

      result = described_class.call(
        context: context,
        path: path_for(visible_document),
        archived: false
      )

      expect(result.ok?).to be(true)
      expect(result.data[:archived]).to be(false)
      expect(visible_document.reload).not_to be_archived
    end

    it "is idempotent when already archived or already live" do
      archive_once = described_class.call(context: context, path: path_for(visible_document), archived: true)
      archive_again = described_class.call(context: context, path: path_for(visible_document), archived: true)
      expect(archive_once.ok?).to be(true)
      expect(archive_again.ok?).to be(true)
      expect(visible_document.reload).to be_archived

      unarchive_once = described_class.call(context: context, path: path_for(visible_document), archived: false)
      unarchive_again = described_class.call(context: context, path: path_for(visible_document), archived: false)
      expect(unarchive_once.ok?).to be(true)
      expect(unarchive_again.ok?).to be(true)
      expect(visible_document.reload).not_to be_archived
    end

    it "rejects archive when the caller cannot update the document" do
      result = described_class.call(
        context: context,
        path: path_for(restricted_document),
        archived: true
      )
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("not_authorized")
      expect(restricted_document.reload).not_to be_archived
    end

    it "requires archived explicitly" do
      result = described_class.call(context: context, path: path_for(visible_document))
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("validation_failed")
    end
  end

  describe AgentTools::SearchOrganization do
    it "returns viewable Clarity hits" do
      Document.rebuild_pg_search_documents
      result = described_class.call(context: context, query: "Visible MCP Clarity Doc")
      titles = Array(result.data[:clarity_documents]).map { |row| row[:title] }

      expect(result.ok?).to be(true)
      expect(titles).to include("Visible MCP Clarity Doc")
      expect(titles).not_to include("Restricted MCP Clarity Doc")
    end
  end
end
