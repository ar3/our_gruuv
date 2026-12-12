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
      expect(response.body).to include("Draft started")
      expect(response.body).to include("last saved")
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
      expect(draft.dirty).to eq(true)
      expect(draft.blocks_array.first.dig("content", 0, "text")).to eq("Suggested body")

      get review_organization_clarity_document_draft_path(organization, document, draft)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Review drafted changes")
      # Diffy wraps the changed span in <strong>, so the full title is not contiguous HTML.
      expect(response.body).to match(/Suggested titl.*e/m)
      expect(response.body).to include("Draft started")
      expect(response.body).to include("by #{other_person.display_name}")
      expect(response.body).to include("last edited")
      expect(response.body).to include("Publish without re-verifying")
      expect(response.body).to include("One of the admins of this document has to publish this")
      expect(response.body).to include("If accepting or rejecting")
    end
  end

  describe "owner publish" do
    it "publishes from the draft review page and can re-verify" do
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

      draft = document.document_drafts.find_by!(company_teammate: owner)
      get review_organization_clarity_document_draft_path(organization, document, draft)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Publish and re-verify")
      expect(response.body).to include("Accept all")
      expect(response.body).to include("Reject all")
      expect(response.body).to include("If accepting or rejecting")
      expect(response.body).to include("Accept")

      expect {
        post publish_organization_clarity_document_draft_path(organization, document, draft),
             params: { publish_mode: "reverify" }
      }.to change { document.document_drafts.count }.by(-1)

      document.reload
      outcome = document.document_draft_adopt_outcomes.newest_first.first
      expect(outcome).to be_present
      expect(response).to redirect_to(
        organization_clarity_document_draft_adopt_outcome_path(organization, document, outcome)
      )
      expect(document.title).to eq("Escalation Guide v2")
      expect(document.blocks.map(&:content).join).to include("Published from draft")
      expect(document.rendered_html).to include("Published from draft")
      expect(document.verified_at).to be_within(3.seconds).of(Time.current)

      get organization_clarity_document_path(organization, document)
      expect(response.body).to include("Published from draft")
      expect(response.body).not_to include("Published body")
      expect(response.body).to include("Archive document")
      expect(response.body).to include("Recent draft reviews")
    end

    it "lets an owner selectively accept and reject changes from someone else's draft" do
      document = create(
        :document,
        :with_text_block,
        organization: organization,
        owner: owner,
        title: "Escalation Guide",
        body: "Published body"
      )
      draft = create(
        :document_draft,
        document: document,
        company_teammate: other,
        title: "Suggested title",
        kind: document.kind,
        owner_key: document.owner_key_value,
        blocks_json: JSON.parse(blocks_payload("Suggested body")),
        rendered_html: "<p>Suggested body</p>",
        base_published_at: document.published_at
      )
      expect(draft.reload.dirty).to eq(true)

      sign_in_as_teammate_for_request(owner_person, organization)
      get review_organization_clarity_document_draft_path(organization, document, draft)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("by #{other_person.display_name}")
      expect(response.body).not_to include("One of the admins of this document has to publish this")

      post publish_organization_clarity_document_draft_path(organization, document, draft),
           params: {
             publish_mode: "keep_verified",
             decisions: {
               fields: { title: "reject" },
               blocks: { "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa" => "accept" }
             }
           }
      expect(response).to be_redirect, -> { "expected redirect, got #{response.status}: #{response.body[0..500]}" }
      document.reload
      outcome = document.document_draft_adopt_outcomes.newest_first.first
      expect(outcome).to be_present, -> { "missing outcome; flash=#{flash.to_hash}; location=#{response.redirect_url}" }
      expect(response).to redirect_to(
        organization_clarity_document_draft_adopt_outcome_path(organization, document, outcome)
      )
      expect(document.title).to eq("Escalation Guide")
      expect(document.blocks.map(&:content).join).to include("Suggested body")

      get organization_clarity_document_draft_adopt_outcome_path(organization, document, outcome)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Accepted")
      expect(response.body).to include("Rejected")
    end
  end

  describe "show draft awareness" do
    it "shows Edit to non-owners who can only draft" do
      document = create(:document, :with_text_block, organization: organization, owner: owner)
      sign_in_as_teammate_for_request(other_person, organization)

      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include(edit_organization_clarity_document_path(organization, document))
      expect(response.body).not_to include("You have unpublished draft changes")
      expect(response.body).to include("No unpublished drafts")
    end

    it "lists dirty drafts for everyone and links to that author's review" do
      document = create(
        :document,
        :with_text_block,
        organization: organization,
        owner: owner,
        title: "Escalation Guide",
        body: "Published body"
      )
      draft = create(
        :document_draft,
        document: document,
        company_teammate: other,
        title: "Suggested title",
        kind: document.kind,
        owner_key: document.owner_key_value,
        blocks_json: JSON.parse(blocks_payload("Suggested body")),
        rendered_html: "<p>Suggested body</p>",
        base_published_at: document.published_at
      )

      sign_in_as_teammate_for_request(owner_person, organization)
      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("clarity-document-drafts")
      expect(response.body).to include(other_person.display_name)
      expect(response.body).to include(review_organization_clarity_document_draft_path(organization, document, draft))
      expect(response.body).to include("View drafts")

      sign_in_as_teammate_for_request(other_person, organization)
      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Unpublished draft")
      expect(response.body).to include("You have unpublished draft changes")
      expect(response.body).to include(review_organization_clarity_document_draft_path(organization, document, draft))
      expect(response.body).to include(other_person.display_name)
    end
  end

  describe "index drafts discovery" do
    it "filters to publishable docs with dirty drafts when that filter is applied" do
      mine = create(:document, :with_text_block, organization: organization, owner: owner, title: "Owner Doc")
      theirs = create(:document, :with_text_block, organization: organization, owner: other, title: "Other Doc")
      create(
        :document_draft,
        document: mine,
        company_teammate: other,
        title: "Changed",
        kind: mine.kind,
        owner_key: mine.owner_key_value,
        blocks_json: JSON.parse(blocks_payload("Changed body")),
        rendered_html: "<p>Changed body</p>",
        base_published_at: mine.published_at
      )
      create(
        :document_draft,
        document: theirs,
        company_teammate: owner,
        title: "Also changed",
        kind: theirs.kind,
        owner_key: theirs.owner_key_value,
        blocks_json: JSON.parse(blocks_payload("Also changed")),
        rendered_html: "<p>Also changed</p>",
        base_published_at: theirs.published_at
      )

      sign_in_as_teammate_for_request(owner_person, organization)
      get organization_clarity_documents_path(organization, drafts: "publishable", view: "drafts", spotlight: "drafts")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Docs with dirty drafts")
      expect(response.body).to include("Owner Doc")
      expect(response.body).not_to include("Other Doc")
      expect(response.body).to include("dirty draft")
      expect(response.body).to include("clarity-document-drafts")
      expect(response.body).to include("Has drafts I can publish")
      expect(response.body).to include('aria-label="Drafts filter"')
      expect(response.body.index("card-footer")).to be < response.body.index("Owner Doc")
    end

    it "keeps the full list when only the drafts spotlight is chosen" do
      with_draft = create(:document, :with_text_block, organization: organization, owner: owner, title: "Has Draft Doc")
      create(:document, :with_text_block, organization: organization, owner: owner, title: "Clean Doc")
      create(
        :document_draft,
        document: with_draft,
        company_teammate: other,
        title: "Changed",
        kind: with_draft.kind,
        owner_key: with_draft.owner_key_value,
        blocks_json: JSON.parse(blocks_payload("Changed body")),
        rendered_html: "<p>Changed body</p>",
        base_published_at: with_draft.published_at
      )

      sign_in_as_teammate_for_request(owner_person, organization)
      get organization_clarity_documents_path(organization, spotlight: "drafts")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Docs with dirty drafts")
      expect(response.body).to include("Has Draft Doc")
      expect(response.body).to include("Clean Doc")
      # Footer always offers the drafts quick filter; spotlight alone must not apply it.
      expect(response.body).to include("Has drafts I can publish")
      expect(response.body).to include('aria-label="Drafts filter"')
    end
  end
end
