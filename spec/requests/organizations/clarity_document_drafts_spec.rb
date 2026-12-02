# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library drafts + publish", type: :request do
  let(:organization) { create(:organization) }
  let(:owner_person) { create(:person) }
  let!(:owner) { create(:teammate, :unassigned_employee, person: owner_person, organization: organization) }
  let(:other_person) { create(:person) }
  let!(:other) { create(:teammate, :unassigned_employee, person: other_person, organization: organization) }

  before { PaperTrail.enabled = false }
  after { PaperTrail.enabled = true }

  def blocks_payload(text)
    [
      {
        "id" => "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
        "type" => "paragraph",
        "props" => {},
        "content" => [{ "type" => "text", "text" => text, "styles" => {} }],
        "children" => []
      }
    ].to_json
  end

  describe "non-owner draft editing" do
    it "lets any teammate open edit and autosave a private draft without changing published content" do
      document = create(
        :document,
        :with_text_block,
        organization: organization,
        owner: owner,
        title: "Escalation Guide",
        body: "Published body"
      )

      sign_in_as_teammate_for_request(other_person, organization)

      get edit_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Review drafted changes")
      expect(response.body).to include("Discard draft")
      expect(response.body).to include("Draft autosaves privately")
      expect(response.body).not_to include("Publish without re-verifying")

      expect(document.document_drafts.where(company_teammate: other)).to exist

      expect {
        patch autosave_draft_organization_clarity_document_path(organization, document),
              params: {
                document: {
                  title: "Suggested title",
                  kind: document.kind,
                  owner_key: document.owner_key_value,
                  blocks_json: blocks_payload("Suggested body"),
                  rendered_html: "<p>Suggested body</p>"
                }
              },
              as: :json
      }.not_to change(DocumentDraft, :count)

      expect(response).to have_http_status(:success)
      expect(response.parsed_body["ok"]).to eq(true)
      expect(response.parsed_body["dirty"]).to eq(true)

      document.reload
      expect(document.title).to eq("Escalation Guide")
      expect(document.blocks.map(&:content).join).to include("Published body")
      expect(document.blocks.map(&:content).join).not_to include("Suggested body")

      draft = document.document_drafts.find_by!(company_teammate: other)
      expect(draft.title).to eq("Suggested title")
      expect(draft.blocks_array.first.dig("content", 0, "text")).to eq("Suggested body")

      get review_draft_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Review drafted changes")
      # Diffy wraps the changed span in <strong>, so the full title is not contiguous HTML.
      expect(response.body).to match(/Suggested titl.*e/m)
      expect(response.body).to include("Publish without re-verifying")
      expect(response.body).to include("One of the admins of this document has to publish this")
    end
  end

  describe "owner publish" do
    it "publishes from the review page and can re-verify" do
      document = create(
        :document,
        :with_text_block,
        organization: organization,
        owner: owner,
        title: "Escalation Guide",
        body: "Published body"
      )
      sign_in_as_teammate_for_request(owner_person, organization)

      patch autosave_draft_organization_clarity_document_path(organization, document),
            params: {
              document: {
                title: "Escalation Guide v2",
                kind: document.kind,
                owner_key: document.owner_key_value,
                blocks_json: blocks_payload("Published from draft"),
                rendered_html: "<p>Published from draft</p>"
              }
            },
            as: :json
      expect(response).to have_http_status(:success)

      get review_draft_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Publish and re-verify")
      expect(response.body).to include("Changed")

      expect {
        post publish_organization_clarity_document_path(organization, document),
             params: { publish_mode: "reverify" }
      }.to change { document.document_drafts.count }.by(-1)

      document.reload
      expect(response).to redirect_to(organization_clarity_document_path(organization, document))
      expect(document.title).to eq("Escalation Guide v2")
      expect(document.blocks.map(&:content).join).to include("Published from draft")
      expect(document.rendered_html).to include("Published from draft")
      expect(document.verified_at).to be_within(3.seconds).of(Time.current)

      get organization_clarity_document_path(organization, document)
      expect(response.body).to include("Published from draft")
      expect(response.body).not_to include("Published body")
      expect(response.body).to include("Archive document")
    end
  end

  describe "show edit affordance" do
    it "shows Edit to non-owners who can only draft" do
      document = create(:document, :with_text_block, organization: organization, owner: owner)
      sign_in_as_teammate_for_request(other_person, organization)

      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(edit_organization_clarity_document_path(organization, document))
    end
  end
end
