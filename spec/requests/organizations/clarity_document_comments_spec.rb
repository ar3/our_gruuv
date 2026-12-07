# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Clarity Library block comments", type: :request do
  let(:organization) { create(:organization) }
  let(:owner_person) { create(:person) }
  let!(:owner) { create(:teammate, :unassigned_employee, person: owner_person, organization: organization) }
  let(:viewer_person) { create(:person) }
  let!(:viewer) { create(:teammate, :unassigned_employee, person: viewer_person, organization: organization) }
  let(:outsider_person) { create(:person) }
  let!(:outsider) { create(:teammate, :unassigned_employee, person: outsider_person, organization: organization) }
  let!(:document) do
    create(
      :document,
      :with_text_block,
      organization: organization,
      owner: owner,
      title: "Commentable Playbook",
      body: "Escalate to the on-call lead."
    )
  end
  let(:block) { document.blocks.first }

  before { PaperTrail.enabled = false }
  after { PaperTrail.enabled = true }

  describe "GET document show" do
    it "shows a comment count that opens the block thread" do
      create(:comment, organization: organization, creator: viewer_person, commentable: block, body: "Who pages backup?")
      sign_in_as_teammate_for_request(viewer_person, organization)

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("clarityLibraryShowPageHelp")
      expect(response.body).to include("Escalate to the on-call lead.")
      expect(response.body).to include("commentable_type=Block")
      expect(response.body).to include("commentable_id=#{block.id}")
      expect(response.body).to include("1 comment on this block")
      expect(response.body).to include("clarity-reader-block--has-comments")
    end

    it "counts unresolved comments in the Quick View caption" do
      create(:comment, organization: organization, creator: viewer_person, commentable: block, body: "Still open")
      sign_in_as_teammate_for_request(viewer_person, organization)

      get organization_clarity_documents_path(organization, doc: document.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("1 open comment")
    end

    it "hides comment controls on empty lines" do
      ClarityLibrary::BlockNote::SyncBlocks.call(
        document: document,
        blocks_json: [
          {
            "id" => block.uuid,
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Escalate to the on-call lead.", "styles" => {} }],
            "children" => []
          },
          {
            "id" => "cccccccc-cccc-cccc-cccc-cccccccccccc",
            "type" => "paragraph",
            "props" => {},
            "content" => [],
            "children" => []
          }
        ]
      )
      empty_block = document.blocks.find_by!(uuid: "cccccccc-cccc-cccc-cccc-cccccccccccc")
      sign_in_as_teammate_for_request(viewer_person, organization)

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Escalate to the on-call lead.")
      expect(response.body).to include("commentable_id=#{block.id}")
      expect(response.body).not_to include("commentable_id=#{empty_block.id}")
      expect(response.body).to include("clarity-reader-block__comments")
    end

    it "keeps comments for removed blocks on the document" do
      create(:comment, organization: organization, creator: owner_person, commentable: block, body: "Keep this thread")
      block.update!(discarded_at: Time.current)
      sign_in_as_teammate_for_request(owner_person, organization)

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Comments on content that no longer exists")
      expect(response.body).to include("Escalate to the on-call lead.")
      expect(response.body).to include("commentable_type=Block")
      expect(response.body).to include("commentable_id=#{block.id}")
    end
  end

  describe "block comment thread" do
    it "shows the commented block with faded neighbors" do
      ClarityLibrary::BlockNote::SyncBlocks.call(
        document: document,
        blocks_json: [
          {
            "id" => "dddddddd-dddd-dddd-dddd-dddddddddddd",
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Previous context line.", "styles" => {} }],
            "children" => []
          },
          {
            "id" => block.uuid,
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Escalate to the on-call lead.", "styles" => {} }],
            "children" => []
          },
          {
            "id" => "eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee",
            "type" => "paragraph",
            "props" => {},
            "content" => [{ "type" => "text", "text" => "Next context line.", "styles" => {} }],
            "children" => []
          }
        ]
      )
      current = document.blocks.find_by!(uuid: block.uuid)
      sign_in_as_teammate_for_request(viewer_person, organization)

      get organization_comments_path(organization, commentable_type: "Block", commentable_id: current.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Commenting on")
      expect(response.body).to include("Commentable Playbook")
      expect(response.body).to include("Previous context line.")
      expect(response.body).to include("Escalate to the on-call lead.")
      expect(response.body).to include("Next context line.")
      expect(response.body).to include("clarity-comment-neighbor")
      expect(response.body).to include("clarity-comment-block-current")
    end

    it "lets a viewer comment, reply, and resolve" do
      sign_in_as_teammate_for_request(viewer_person, organization)

      get organization_comments_path(organization, commentable_type: "Block", commentable_id: block.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Comments on this block")
      expect(response.body).to include("Post Comment")

      expect {
        post organization_comments_path(organization), params: {
          comment: {
            body: "Add the backup pager.",
            commentable_type: "Block",
            commentable_id: block.id
          }
        }
      }.to change(Comment, :count).by(1)

      root = Comment.last
      expect(response).to redirect_to(organization_comments_path(organization, commentable_type: "Block", commentable_id: block.id))

      post organization_comments_path(organization), params: {
        comment: {
          body: "Backup is the manager.",
          commentable_type: "Comment",
          commentable_id: root.id
        }
      }
      expect(Comment.last.body).to eq("Backup is the manager.")

      patch resolve_organization_comment_path(organization, root)
      expect(root.reload.resolved_at).not_to be_nil
    end

    it "hides the thread from a teammate who cannot see the document" do
      hidden = create(
        :document,
        :with_text_block,
        :owner_only,
        organization: organization,
        owner: owner,
        title: "Private notes",
        body: "Owners only body."
      )
      hidden_block = hidden.blocks.first
      sign_in_as_teammate_for_request(outsider_person, organization)

      get organization_comments_path(organization, commentable_type: "Block", commentable_id: hidden_block.id)
      expect(response).not_to have_http_status(:success)

      expect {
        post organization_comments_path(organization), params: {
          comment: {
            body: "I should not comment.",
            commentable_type: "Block",
            commentable_id: hidden_block.id
          }
        }
      }.not_to change(Comment, :count)
    end
  end

  describe "Something Interesting" do
    it "shows a new block comment to the document owner" do
      create(:comment, organization: organization, creator: viewer_person, commentable: block, body: "Owner should see this")
      sign_in_as_teammate_for_request(owner_person, organization)

      get something_interesting_organization_get_shit_done_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("New comments on Clarity blocks")
      expect(response.body).to include("Owner should see this")
      expect(response.body).to include("Commentable Playbook")
    end

    it "shows a later comment to a prior thread participant" do
      create(:comment, organization: organization, creator: viewer_person, commentable: block, body: "I joined this thread")
      create(:comment, organization: organization, creator: owner_person, commentable: block, body: "Thanks for joining")
      sign_in_as_teammate_for_request(viewer_person, organization)

      get something_interesting_organization_get_shit_done_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Thanks for joining")
    end
  end
end
