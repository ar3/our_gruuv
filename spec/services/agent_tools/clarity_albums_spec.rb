# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AgentTools Clarity albums", type: :service do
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

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: other_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
  end

  def album_path(album)
    AgentTools::RecordPaths.clarity_album_path(context, album)
  end

  def document_path(document)
    AgentTools::RecordPaths.clarity_document_path(context, document)
  end

  describe AgentTools::ListClarityAlbums do
    it "lists album names and hides restricted document titles" do
      album = create(:clarity_album, organization: organization, name: "HR")
      visible = create(:document, organization: organization, owner: teammate, title: "Visible HR Doc")
      hidden = create(:document, :owner_only, organization: organization, owner: other_teammate, title: "Hidden HR Doc")
      album.clarity_album_documents.create!(document: visible)
      album.clarity_album_documents.create!(document: hidden)

      result = described_class.call(context: context)
      row = result.data[:albums].find { |item| item[:name] == "HR" }

      expect(result.ok?).to be(true)
      expect(row[:path]).to eq(album_path(album))
      expect(row[:viewable_document_count]).to eq(1)
      expect(row[:restricted_document_count]).to eq(1)
      expect(result.data.to_s).not_to include("Hidden HR Doc")
    end
  end

  describe AgentTools::GetClarityAlbum do
    it "returns children and viewable documents only" do
      parent = create(:clarity_album, organization: organization, name: "Product")
      child = create(:clarity_album, organization: organization, name: "HR Docs", parent_album: parent)
      visible = create(:document, organization: organization, owner: teammate, title: "Product SOP")
      hidden = create(:document, :owner_only, organization: organization, owner: other_teammate, title: "Secret SOP")
      parent.clarity_album_documents.create!(document: visible)
      parent.clarity_album_documents.create!(document: hidden)

      result = described_class.call(context: context, path: album_path(parent))
      album = result.data[:album]

      expect(result.ok?).to be(true)
      expect(album[:children].map { |row| row[:name] }).to include("HR Docs")
      expect(album[:documents].map { |row| row[:title] }).to include("Product SOP")
      expect(album[:documents].map { |row| row[:title] }).not_to include("Secret SOP")
      expect(album[:restricted_document_count]).to eq(1)
      expect(child).to be_present
    end
  end

  describe AgentTools::CreateClarityAlbum do
    it "creates a nested album and errors on a duplicate sibling name" do
      parent = AgentTools::CreateClarityAlbum.call(context: context, name: "Operations")
      expect(parent.ok?).to be(true)

      child = described_class.call(
        context: context,
        name: "HR Docs",
        parent_album_path: parent.data[:album][:path]
      )
      expect(child.ok?).to be(true)

      duplicate = described_class.call(
        context: context,
        name: "hr docs",
        parent_album_path: parent.data[:album][:path]
      )
      expect(duplicate.ok?).to be(false)
      expect(duplicate.error_code).to eq("validation_failed")
    end
  end

  describe AgentTools::FileClarityDocument do
    it "files a document the caller can publish and lists it by album_path" do
      album = create(:clarity_album, organization: organization, name: "Playbooks")
      document = create(:document, organization: organization, owner: teammate, title: "Filed playbook")

      result = described_class.call(
        context: context,
        path: document_path(document),
        album_path: album_path(album)
      )
      expect(result.ok?).to be(true)
      expect(document.reload.clarity_albums).to include(album)

      listed = AgentTools::ListClarityDocuments.call(context: context, album_path: album_path(album))
      expect(listed.data[:documents].map { |row| row[:title] }).to include("Filed playbook")
    end

    it "rejects filing a document the caller cannot publish" do
      album = create(:clarity_album, organization: organization, name: "Playbooks")
      document = create(
        :document,
        organization: organization,
        owner: other_teammate,
        title: "Someone else's doc"
      )

      result = described_class.call(
        context: context,
        path: document_path(document),
        album_path: album_path(album)
      )
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("not_authorized")
    end
  end

  describe AgentTools::CreateDraftClarityDocument do
    it "files a new draft into album_paths" do
      album = create(:clarity_album, organization: organization, name: "Sales")
      result = described_class.call(
        context: context,
        title: "Sales import",
        album_paths: [album_path(album)]
      )

      expect(result.ok?).to be(true)
      document = Document.find_by!(title: "Sales import")
      expect(document.clarity_albums).to include(album)
    end
  end
end
