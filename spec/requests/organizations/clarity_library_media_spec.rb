# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library media + embeds", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:person_teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }

  before do
    PaperTrail.enabled = false
    sign_in_as_teammate_for_request(person, organization)
  end

  after do
    PaperTrail.enabled = true
  end

  describe "POST clarity library images" do
    it "uploads an image under an org-prefixed ActiveStorage key" do
      file = fixture_file_upload("logo.png", "image/png")

      expect {
        post organization_clarity_library_images_path(organization), params: { file: file }
      }.to change(ActiveStorage::Blob, :count).by(1)

      expect(response).to have_http_status(:created)
      payload = response.parsed_body
      expect(payload["url"]).to be_present
      expect(payload["key"]).to start_with("clarity_library/org_#{organization.id}/")
    end
  end

  describe "GET clarity embed targets" do
    it "returns searchable OG assets for the picker" do
      create(:document, organization: organization, owner: person_teammate, title: "Embeddable Handbook")

      get organization_clarity_embed_targets_path(organization), params: { q: "Embeddable" }

      expect(response).to have_http_status(:success)
      results = response.parsed_body.fetch("results")
      expect(results).not_to be_empty
      expect(results.first["url"]).to include("embed=1")
      expect(results.first["type"]).to eq("document")
    end

    it "does not dump the catalog for blank or single-character queries" do
      create(:document, organization: organization, owner: person_teammate, title: "Embeddable Handbook")

      get organization_clarity_embed_targets_path(organization), params: { q: "" }
      expect(response).to have_http_status(:success)
      expect(response.parsed_body.fetch("results")).to eq([])

      get organization_clarity_embed_targets_path(organization), params: { q: "E" }
      expect(response).to have_http_status(:success)
      expect(response.parsed_body.fetch("results")).to eq([])
    end
  end

  describe "GET clarity document show embed mode" do
    it "renders compact chrome for ?embed=1" do
      document = create(
        :document,
        :with_text_block,
        organization: organization,
        owner: person_teammate,
        title: "Embedded Doc",
        body: "Compact body copy"
      )

      get organization_clarity_document_path(organization, document, embed: 1)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("embed-mode")
      expect(response.body).to include("Embedded Doc")
      expect(response.body).to include("Compact body copy")
      expect(response.body).not_to include("vertical-nav-top-bar")
      expect(response.body).not_to include("Actions")
      expect(response.body).not_to include("React to the document")
    end
  end

  describe "GET edit includes upload + embed search hooks" do
    it "exposes upload and embed search URLs on the editor root" do
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate)

      get edit_organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_clarity_library_images_path(organization))
      expect(response.body).to include(organization_clarity_embed_targets_path(organization))
      expect(response.body).to include("clarity_editor_boot")
      expect(response.body).to include("data-clarity-editor-module-url")
      expect(response.body).to include("modulepreload")
    end
  end
end
