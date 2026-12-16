# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::ClarityDocuments", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:manager) { create(:person) }
  let(:other_person) { create(:person) }
  let!(:person_teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }
  let!(:manager_teammate) do
    create(:teammate, :unassigned_employee, :maap_manager, person: manager, organization: organization)
  end
  let!(:other_teammate) { create(:teammate, :unassigned_employee, person: other_person, organization: organization) }
  let(:assignment) { create(:assignment, company: organization, title: "Support Lead") }

  before do
    PaperTrail.enabled = false
  end

  after do
    PaperTrail.enabled = true
  end

  describe "GET index" do
    before { sign_in_as_teammate_for_request(person, organization) }

    it "renders the default Quick View" do
      album = create(:clarity_album, organization: organization, name: "Playbooks")
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Shared Process", body: "How we do the work.")
      album.clarity_album_documents.create!(document: document)

      get organization_clarity_documents_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("#{organization.name} Library")
      expect(response.body).to include("Quick View")
      expect(response.body).to include("Switch object")
      expect(response.body).to include("Switch page type")
      expect(response.body).to include("clarityLibraryIndexPageHelp")
      expect(response.body).to include("Goal of this page")
      expect(response.body).to include("Playbooks")
      expect(response.body).to include("(1)")
      expect(response.body).not_to include("1 document")
      expect(response.body).to include("Shared Process")
      expect(response.body).to include("Select a document to read it here.")
      expect(response.body).to include("Loading document")
      expect(response.body).to include("clarity-quick-view-loading")
      expect(response.body).not_to include("How we do the work.")
      expect(response.body).to include("Add new Document")
      expect(response.body).to include("Spotlight")
      expect(response.body).to include("Customize View")
      expect(response.body).to include("Modify Filters")
      expect(response.body).to include("btn-group-xs")
      expect(response.body).to include("spotlight-footer-quick-filter")
      expect(response.body).to include("Has drafts I can publish")
      expect(response.body).to include("Relevant to me")
      expect(response.body).to include('aria-label="Drafts filter"')
      expect(response.body).to include('aria-label="Relevance filter"')
      expect(response.body).to include("popovertarget=")
      expect(response.body).to include('popover="auto"')
      expect(response.body).to include("spotlight-footer-popover")
      expect(response.body).to include("Quick View")
      expect(response.body).to include("Albums")
      expect(response.body).to include("Sort:")
      expect(response.body).to include("Name")
      expect(response.body).not_to include("Change filters in")
      expect(response.body).to include(organization_clarity_albums_path(organization))
      expect(response.body).to include(organization_clarity_album_path(organization, album))
      expect(response.body).to include(quick_view_organization_clarity_document_path(organization, document))
      expect(response.body).to include("clarity_quick_view")
      expect(response.body).to include("quick-view-rail-col")
      expect(response.body).to include("<details")
      expect(response.body).to include("Healthy")
      expect(response.body).to include("bi-link-45deg")
      expect(response.body).to include(customize_view_organization_clarity_documents_path(organization))
      # Spotlight card (with footer) comes before the document list.
      expect(response.body.index("card-footer")).to be < response.body.index("Shared Process")
    end

    it "aligns sibling documents and child albums in Quick View" do
      parent = create(:clarity_album, organization: organization, name: "Parent Album")
      child = create(:clarity_album, organization: organization, name: "Child Album", parent_album: parent)
      filed = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Sibling Doc")
      nested = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Nested Child Doc")
      parent.clarity_album_documents.create!(document: filed)
      child.clarity_album_documents.create!(document: nested)

      get organization_clarity_documents_path(organization, view: "quick_view")

      expect(response).to have_http_status(:success)
      expect(response.body).to include('data-depth="0"')
      expect(response.body).to include('data-depth="1"')
      expect(response.body).to include("clarity-quick-view-leading")
      expect(response.body).to include("clarity-quick-view-album__chevron")
      expect(response.body).to match(
        /clarity-quick-view-doc[^>]*data-depth="1"[^>]*>[\s\S]*?Sibling Doc/
      )
      expect(response.body).to match(
        /clarity-quick-view-album__summary[^>]*data-depth="1"[^>]*>[\s\S]*?Child Album/
      )
      expect(response.body).to include("(1/2)")
      expect(response.body).to include("(1)")
      expect(response.body.scan(/padding-left: 1\.25rem/).size).to be >= 2
    end

    it "filters to documents relevant to the current teammate" do
      mine = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Owned By Me Doc")
      linked_assignment = create(:assignment, company: organization, title: "My Linked Assignment")
      create(:assignment_tenure, teammate: person_teammate, assignment: linked_assignment, anticipated_energy_percentage: 40)
      linked = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Linked Assignment Doc")
      linked.document_links.create!(linkable: linked_assignment)
      unrelated = create(:document, :with_text_block, organization: organization, owner: other_teammate, title: "Unrelated Library Doc")

      get organization_clarity_documents_path(organization, view: "list", relevant: "me")

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Relevant to me")
      expect(response.body).to include(mine.title)
      expect(response.body).to include(linked.title)
      expect(response.body).not_to include(unrelated.title)
    end

    it "keeps the list view available" do
      create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Shared Process")

      get organization_clarity_documents_path(organization, view: "list")

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Shared Process")
      expect(response.body).to include("Owned by")
      expect(response.body).to include("Viewable by Everyone at #{organization.display_name}")
    end

    it "renders selected document content on the index and lazy-loads Quick View" do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: person_teammate,
                        title: "Quick Read Doc",
                        body: "Lazy loaded body text.")

      get organization_clarity_documents_path(organization, doc: document.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Quick Read Doc")
      expect(response.body).to include("Lazy loaded body text.")
      expect(response.body).to include("Open full page")
      expect(response.body).to include(organization_clarity_document_path(organization, document))
      expect(response.body).to include("This doc is managed by")
      expect(response.body).to include("teammate #{person_teammate.person.display_name}")
      expect(response.body).to include(organization_company_teammate_path(organization, person_teammate))
      expect(response.body).to include("was last published on")
      expect(response.body).to include("0 open comments")
      expect(response.body).to include("is currently")
      expect(response.body).to include("We keep our library clean with your help")
      expect(response.body).to include("this doc")
      expect(response.body).to include("rate the helpfulness of the content")
      expect(response.body.index("Lazy loaded body text.")).to be < response.body.index("This doc is managed by")
      expect(response.body).not_to include("Edit document")
      expect(response.body).not_to include("React to the document:")

      get quick_view_organization_clarity_document_path(organization, document),
          headers: { "Turbo-Frame" => "clarity_quick_view" }

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Quick Read Doc")
      expect(response.body).to include("Lazy loaded body text.")
      expect(response.body).to include("Open full page")
      expect(response.body).to include("This doc is managed by")
      expect(response.body).to include("teammate #{person_teammate.person.display_name}")
      expect(response.body).to include(organization_company_teammate_path(organization, person_teammate))
      expect(response.body).to include("We keep our library clean with your help")

      get quick_view_organization_clarity_document_path(organization, document)
      expect(response).to redirect_to(organization_clarity_documents_path(organization, doc: document.id))
    end

    it "renders customize view and applies params back to the index" do
      get customize_view_organization_clarity_documents_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Customize #{organization.name} Library View")
      expect(response.body).to include("Has drafts I can publish")
      expect(response.body).to include("Relevant to me")
      expect(response.body).to include("How-to / SOP")
      expect(response.body).to include("Quick View")
      expect(response.body).to include("Drafts")
      expect(response.body).to include("Unfiled")
      expect(response.body).to include("Albums")

      patch update_view_organization_clarity_documents_path(organization),
            params: {
              drafts: "publishable",
              relevant: "me",
              view: "drafts",
              spotlight: "drafts",
              kinds: %w[how_to playbook]
            }
      expect(response).to redirect_to(
        organization_clarity_documents_path(
          organization,
          drafts: "publishable",
          relevant: "me",
          view: "drafts",
          spotlight: "drafts",
          kinds: %w[how_to playbook]
        )
      )
    end

    it "renders the albums view and filters unfiled documents" do
      album = create(:clarity_album, organization: organization, name: "Browse Album")
      filed = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Filed List Doc")
      create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Unfiled List Doc")
      album.clarity_album_documents.create!(document: filed)

      get organization_clarity_documents_path(organization, view: "albums")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Browse Album")
      expect(response.body).to include("(1)")
      expect(response.body).to include("Filed List Doc")
      expect(response.body).to include("Unfiled List Doc")

      get organization_clarity_documents_path(organization, view: "list", unfiled: "1")
      expect(response.body).to include("Unfiled List Doc")
      expect(response.body).not_to include("Filed List Doc")
    end

    it "aligns sibling documents and child albums in the albums view" do
      parent = create(:clarity_album, organization: organization, name: "Albums Parent")
      create(:clarity_album, organization: organization, name: "Albums Child", parent_album: parent)
      filed = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Albums Sibling Doc")
      parent.clarity_album_documents.create!(document: filed)

      get organization_clarity_documents_path(organization, view: "albums")

      expect(response).to have_http_status(:success)
      expect(response.body).to match(
        /clarity-album-tree-doc[^>]*data-depth="1"[^>]*>[\s\S]*?Albums Sibling Doc/
      )
      expect(response.body).to match(
        /clarity-album-tree-node[\s\S]*?data-depth="1"[^>]*>[\s\S]*?Albums Child/
      )
      expect(response.body.scan(/padding-left: 1\.25rem/).size).to be >= 2
    end

    it "filters the list by selected kinds" do

      create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "SOP Doc", kind: "how_to")
      create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Playbook Doc", kind: "playbook")

      get organization_clarity_documents_path(organization, kinds: ["how_to"])
      expect(response).to have_http_status(:success)
      expect(response.body).to include("SOP Doc")
      expect(response.body).not_to include("Playbook Doc")
      expect(response.body).to include("How-to / SOP")
    end
  end

  describe "GET show" do
    before { sign_in_as_teammate_for_request(person, organization) }

    it "renders a document with block content and linked assignments" do
      document = create(:document, :with_text_block, :linked_to_assignment,
                        organization: organization,
                        owner: person_teammate,
                        assignment: assignment,
                        title: "Escalation Guide",
                        body: "Page the on-call.",
                        kind: "troubleshooting")

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Escalation Guide")
      expect(response.body).to include("clarityLibraryShowPageHelp")
      expect(response.body).to include("Page the on-call.")
      expect(response.body).to include("Support Lead")
      expect(response.body).to include("Actions")
      expect(response.body).to include("Edit document")
      expect(response.body).to include("Re-verify document")
      expect(response.body).to include("Archive document")
      expect(response.body).to include("Linked Assignments")
      expect(response.body).to include("Linked Teammates")
      expect(response.body).to include("Linked Abilities")
      expect(response.body).to include("Linked Goals")
      expect(response.body).to include("Linked Seats")
      expect(response.body).to include("Linked Titles")
      expect(response.body).to include("Linked Values")
      expect(response.body).to include("Linked Departments")
      expect(response.body).to include("Manage links")
      expect(response.body).to include("Troubleshooting")
      expect(response.body).to include("View full change history")
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("/view_history")
      expect(response.body).to include("item_type=Document")
      expect(response.body).to include("item_id=#{document.id}")
      expect(response.body).to include("View as blocks")
      expect(response.body).to include(blocks_organization_clarity_document_path(organization, document))
      expect(response.body).to include("bi-chat-dots")
      expect(response.body).to include("commentable_type=Block")
      expect(response.body).to include("commentable_id=#{document.blocks.first.id}")
      expect(response.body).to include("clarity-reader-block__comments")
      expect(response.body).to include("clarity-document-body")
      expect(response.body).to include("React to the document: Escalation Guide")
      expect(response.body).to include("May be helpful to others")
      expect(response.body).to include("Some concerns")
      expect(response.body).to include("Healthy")
      # Content should appear before the Actions overview row.
      expect(response.body.index("Page the on-call.")).to be < response.body.index("Actions")
      # React lives below the body — you react after reading.
      expect(response.body.index("Page the on-call.")).to be < response.body.index("React to the document:")
    end

    it "renders a blocks breakdown page" do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: person_teammate,
                        title: "Blocky Guide",
                        body: "First paragraph.")

      get blocks_organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("clarityLibraryBlocksPageHelp")
      expect(response.body).to include("Blocks")
      expect(response.body).to include("Blocky Guide")
      expect(response.body).to include("First paragraph.")
      expect(response.body).to include(document.blocks.first.uuid)
      expect(response.body).to include("Back to document")
    end

    it "renders toggle headings as collapsed details with a summary chevron" do
      document = create(:document,
                        organization: organization,
                        owner: person_teammate,
                        title: "Toggle Guide",
                        body: "temp")
      ClarityLibrary::BlockNote::SyncBlocks.call(
        document: document,
        blocks_json: [
          {
            "id" => "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
            "type" => "heading",
            "props" => { "level" => 1, "isToggleable" => true },
            "content" => [{ "type" => "text", "text" => "Collapsed section", "styles" => {} }],
            "children" => [
              {
                "id" => "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
                "type" => "paragraph",
                "props" => {},
                "content" => [{ "type" => "text", "text" => "Secret steps", "styles" => {} }],
                "children" => []
              }
            ]
          }
        ]
      )
      document.update!(
        rendered_html: <<~HTML
          <div class="bn-block-group" data-node-type="blockGroup">
            <div class="bn-block-outer" data-node-type="blockOuter" data-id="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa">
              <div class="bn-block" data-node-type="blockContainer" data-id="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa">
                <div class="bn-toggle-wrapper bn-toggle-frame" data-show-children="true">
                  <button type="button" class="bn-toggle-button" aria-expanded="true"></button>
                  <div class="bn-toggle-slot">
                    <div class="bn-block-content" data-content-type="heading" data-level="1">
                      <h1 class="bn-inline-content">Collapsed section</h1>
                    </div>
                    <div class="bn-block-group" data-node-type="blockGroup">
                      <div class="bn-block-outer" data-id="bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb">
                        <div class="bn-block-content" data-content-type="paragraph">
                          <p class="bn-inline-content">Secret steps</p>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        HTML
      )

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Toggle Guide")
      expect(response.body).to include("Collapsed section")
      expect(response.body).to include("Secret steps")
      expect(response.body).to include('class="clarity-bn-toggle"')
      expect(response.body).to include("clarity-bn-toggle__summary")
      expect(response.body).not_to match(/<details[^>]*\sopen[\s>]/i)
      expect(response.body).not_to include("bn-toggle-wrapper")
    end

    it "lets the owner re-verify and records a viewer reaction" do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: person_teammate,
                        title: "Needs Verify",
                        verified_at: 100.days.ago)

      patch reverify_organization_clarity_document_path(organization, document)
      expect(response).to redirect_to(organization_clarity_document_path(organization, document))
      expect(document.reload.verified_at).to be_within(5.seconds).of(Time.current)

      expect {
        post organization_clarity_document_reactions_path(organization, document),
             params: {
               document_reaction: {
                 helpfulness: "helpful",
                 trustworthiness: "fully_trustworthy"
               }
             }
      }.to change { document.document_reactions.count }.by(1)

      expect(response).to redirect_to(organization_clarity_document_path(organization, document))

      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("You reacted")
      expect(response.body).to include("Helpful")
      expect(response.body).to include("Trustworthy")
      expect(response.body).to include("Update")
    end

    it "returns to return_to after recording a reaction from an unfurled context" do
      document = create(:document, :with_text_block, :linked_to_assignment,
                        organization: organization,
                        owner: person_teammate,
                        assignment: assignment,
                        title: "Embedded Guide")
      return_to = organization_assignment_path(organization, assignment)

      expect {
        post organization_clarity_document_reactions_path(organization, document),
             params: {
               return_to: return_to,
               document_reaction: {
                 helpfulness: "helpful",
                 trustworthiness: "fully_trustworthy"
               }
             }
      }.to change { document.document_reactions.count }.by(1)

      expect(response).to redirect_to(return_to)
    end

    it "does not let a non-owner re-verify" do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: person_teammate,
                        title: "Owned elsewhere")

      sign_in_as_teammate_for_request(manager, organization)
      patch reverify_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:redirect)
      expect(document.reload.verified_at).to be_within(1.minute).of(document.created_at)
    end

    it "lets a non-owner manage links and open a draft edit" do
      document = create(:document, :with_text_block, :linked_to_assignment,
                        organization: organization,
                        owner: person_teammate,
                        assignment: assignment,
                        title: "Owned by someone else")

      sign_in_as_teammate_for_request(manager, organization)
      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Manage links")
      expect(response.body).to include("Support Lead")
      expect(response.body).to include('aria-label="Edit Document"')
      expect(response.body).to include(edit_organization_clarity_document_path(organization, document))
    end

    it "shows a team owner with a team link and overlapping member avatars" do
      team = create(:team, :library_co_owners, company: organization, name: "Escalation Doc Owners")
      create(:team_member, team: team, company_teammate: person_teammate)
      create(:team_member, team: team, company_teammate: other_teammate)
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: team,
                        title: "Escalation Guide")

      get organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Escalation Doc Owners")
      expect(response.body).to include(organization_team_path(organization, team))
      expect(response.body).to include(organization_company_teammate_path(organization, person_teammate))
      expect(response.body).to include(organization_company_teammate_path(organization, other_teammate))
      expect(response.body).to include(person_teammate.person.preferred_first_then_last_display_name)
      expect(response.body).to include("View full change history")
      expect(response.body).to include("paper_trail")
      expect(response.body).to include("item_type=Document")
      expect(response.body).to include("item_id=#{document.id}")
    end

    it "archives instead of deleting and keeps a paper trail" do
      PaperTrail.enabled = true
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: person_teammate,
                        title: "Soon Archived")

      expect {
        patch archive_organization_clarity_document_path(organization, document)
      }.to change { document.reload.versions.count }.by_at_least(1)

      expect(response).to redirect_to(organization_clarity_documents_path(organization))
      expect(document.reload).to be_archived

      get organization_clarity_documents_path(organization)
      expect(response.body).not_to include("Soon Archived")

      get organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("This document is archived")

      patch unarchive_organization_clarity_document_path(organization, document)
      expect(response).to redirect_to(organization_clarity_document_path(organization, document))
      expect(document.reload).not_to be_archived
    ensure
      PaperTrail.enabled = false
    end
  end

  describe "POST create" do
    before { sign_in_as_teammate_for_request(person, organization) }

    it "creates a document owned by the creator and links when started from an Assignment" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          assignment_id: assignment.id,
          document: {
            title: "New How-To",
            kind: "how_to",
            body: "Follow these steps.",
            owner_key: "CompanyTeammate_#{other_teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)
        .and change(Block, :count).by(1)
        .and change(DocumentLink, :count).by(1)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_assignment_path(organization, assignment))
      expect(document.owner).to eq(person_teammate)
      expect(document.blocks.first.content).to eq("Follow these steps.")
      expect(document.linked_assignments).to contain_exactly(assignment)
    end

    it "creates a document and links when started from a Teammate" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          company_teammate_id: person_teammate.id,
          document: {
            title: "Working with me",
            kind: "profile",
            body: "How I like to collaborate.",
            owner_key: "CompanyTeammate_#{person_teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)
        .and change(DocumentLink, :count).by(1)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_company_teammate_path(organization, person_teammate))
      expect(document.owner).to eq(person_teammate)
      expect(document.linked_teammates).to contain_exactly(person_teammate)
    end

    it "creates a document and links when started from an Ability" do
      ability = create(:ability, company: organization, name: "Escalation Handling")

      expect {
        post organization_clarity_documents_path(organization), params: {
          ability_id: ability.id,
          document: {
            title: "How to escalate",
            kind: "playbook",
            body: "Page the on-call.",
            owner_key: "CompanyTeammate_#{person_teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)
        .and change(DocumentLink, :count).by(1)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_ability_path(organization, ability))
      expect(document.owner).to eq(person_teammate)
      expect(document.linked_abilities).to contain_exactly(ability)
    end

    it "creates a document and links when started from a Goal" do
      goal = create(:goal, creator: person_teammate, owner: person_teammate, title: "Ship Support Playbook", privacy_level: "everyone_in_company")

      expect {
        post organization_clarity_documents_path(organization), params: {
          goal_id: goal.id,
          document: {
            title: "How we ship support",
            kind: "how_to",
            body: "Follow the support playbook.",
            owner_key: "CompanyTeammate_#{person_teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)
        .and change(DocumentLink, :count).by(1)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_goal_path(organization, goal))
      expect(document.owner).to eq(person_teammate)
      expect(document.linked_goals).to contain_exactly(goal)
    end

    it "creates a standalone document without assignment links" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          document: {
            title: "Standalone Guide",
            kind: "faq_reference",
            body: "Library-only content.",
            owner_key: "CompanyTeammate_#{person_teammate.id}"
          }
        }
      }.to change(Document, :count).by(1)
        .and change(DocumentLink, :count).by(0)

      document = Document.order(:id).last
      expect(response).to redirect_to(organization_clarity_document_path(organization, document))
      expect(document.linked_assignments).to be_empty
      expect(document.kind).to eq("faq_reference")
      expect(document.owner_only_visibility?).to eq(true)
      expect(document.author_teammate).to eq(person_teammate)
    end

    it "rejects create when Who can view does not include the creator" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          document: {
            title: "Shared With Other",
            kind: "how_to",
            body: "Creator still needs this.",
            owner_key: "CompanyTeammate_#{person_teammate.id}",
            viewer_key: "CompanyTeammate_#{other_teammate.id}"
          }
        }
      }.not_to change(Document, :count)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Who can view must include you.")
    end

    it "creates a Library co-owners team from Owner and assigns it as owner" do
      expect {
        post organization_clarity_documents_path(organization), params: {
          library_co_owners_team: {
            name: "Co-owned Guide Library Doc Owners",
            member_ids: [ person_teammate.id, other_teammate.id ]
          },
          document: {
            title: "Co-owned Guide",
            kind: "playbook",
            body: "Owned by a library team.",
            owner_key: Organizations::ClarityDocumentsController::CREATE_LIBRARY_CO_OWNERS_KEY
          }
        }
      }.to change(Document, :count).by(1)
        .and change(Team, :count).by(1)

      document = Document.order(:id).last
      team = Team.order(:id).last
      expect(team.team_type).to eq("library_co_owners")
      expect(team.name).to eq("Co-owned Guide Library Doc Owners")
      expect(team.company_teammates).to include(person_teammate, other_teammate)
      expect(document.owner).to eq(team)
    end
  end

  describe "GET edit / PATCH update with BlockNote" do
    before { sign_in_as_teammate_for_request(person, organization) }

    it "renders the BlockNote island on edit and saves multi-block JSON" do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: person_teammate,
                        title: "Editable Guide",
                        body: "Old content")

      get edit_organization_clarity_document_path(organization, document)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("data-clarity-editor-shell")
      expect(response.body).to include("data-clarity-editor-preview")
      expect(response.body).to include("clarity_editor_boot")
      expect(response.body).to include("data-clarity-editor")
      expect(response.body).to include("clarity_editor")
      expect(response.body).to include("Loading the editor")
      expect(response.body).to include("spinner-border")
      expect(response.body).to include("clarity-editor-status__banner")
      expect(response.body).to include("Review drafted changes")
      expect(response.body).to include("Draft started")
      expect(response.body).to include("last saved")
      expect(response.body).to include("document[blocks_json]")
      expect(response.body).to include("Old content")
      expect(response.body).not_to include("Archive document")
      draft = document.document_drafts.find_by!(company_teammate: person_teammate)
      expect(draft).to be_persisted
      expect(response.body).to include(
        review_organization_clarity_document_draft_path(organization, document, draft)
      )

      blocks_json = [
        {
          "id" => "11111111-1111-1111-1111-111111111111",
          "type" => "heading",
          "props" => { "level" => 2 },
          "content" => [{ "type" => "text", "text" => "Updated heading", "styles" => {} }],
          "children" => []
        },
        {
          "id" => "22222222-2222-2222-2222-222222222222",
          "type" => "paragraph",
          "props" => {},
          "content" => [{ "type" => "text", "text" => "Updated body", "styles" => {} }],
          "children" => []
        }
      ].to_json
      rendered_html = <<~HTML
        <div class="bn-block-group" data-node-type="blockGroup">
          <div class="bn-block-content" data-content-type="heading"><h2>Updated heading</h2></div>
          <div class="bn-block-content" data-content-type="paragraph"><p>Updated body</p></div>
        </div>
      HTML

      patch autosave_draft_organization_clarity_document_path(organization, document), params: {
        document: {
          title: "Editable Guide",
          kind: document.kind,
          owner_key: "CompanyTeammate_#{person_teammate.id}",
          blocks_json: blocks_json,
          rendered_html: rendered_html
        }
      }, as: :json
      expect(response).to have_http_status(:success)

      post publish_organization_clarity_document_path(organization, document), params: {
        publish_mode: "keep_verified"
      }

      document.reload
      outcome = document.document_draft_adopt_outcomes.newest_first.first
      expect(outcome).to be_present
      expect(response).to redirect_to(
        organization_clarity_document_draft_adopt_outcome_path(organization, document, outcome)
      )
      expect(document.blocks.count).to eq(2)
      expect(document.blocks.map(&:block_type)).to eq(%w[heading paragraph])
      expect(document.blocks.map(&:content).join).to include("Updated heading").and include("Updated body")
      expect(document.rendered_html).to include("Updated heading")

      get organization_clarity_document_path(organization, document)
      expect(response.body).to include("clarity-document-body")
      expect(response.body).to include("bn-editor")
      expect(response.body).to include("Updated heading")
      expect(response.body).to include("Updated body")
      expect(response.body).to include("clarity_editor")
    end
  end

  describe "DELETE unlink_assignment" do
    it "allows a MAAP manager to unlink without owning the document" do
      document = create(:document, :with_text_block, :linked_to_assignment,
                        organization: organization,
                        owner: person_teammate,
                        assignment: assignment)

      sign_in_as_teammate_for_request(manager, organization)

      expect {
        delete unlink_assignment_organization_clarity_document_path(organization, document, assignment_id: assignment.id)
      }.to change(DocumentLink, :count).by(-1)

      expect(response).to redirect_to(organization_clarity_document_path(organization, document))
      expect(document.reload.linked_assignments).to be_empty
    end
  end

  describe "GET new" do
    before { sign_in_as_teammate_for_request(person, organization) }

    it "shows a will-link indicator without assignment multi-select" do
      get new_organization_clarity_document_path(organization, assignment_id: assignment.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("New #{organization.name} Library document")
      expect(response.body).to include("Will link to Assignment")
      expect(response.body).to include(assignment.title)
      expect(response.body).to include("manage additional links later")
      expect(response.body).to include(%(name="assignment_id"))
      expect(response.body).not_to include("Linked Assignments")
      expect(response.body).to include("data-clarity-editor-shell")
      expect(response.body).to include("clarity_editor_boot")
      expect(response.body).to include("data-clarity-editor")
      expect(response.body).to include("Preparing a blank canvas")
    end

    it "defaults kind to Profile when started from a Teammate" do
      get new_organization_clarity_document_path(organization, company_teammate_id: person_teammate.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Will link to Teammate")
      expect(response.body).to include(%(name="company_teammate_id"))
      expect(response.body).to match(/id="document_kind_profile"[^>]*checked/)
    end

    it "keeps the default kind when started from a Goal" do
      goal = create(:goal, creator: person_teammate, owner: person_teammate, title: "Ship Support Playbook", privacy_level: "everyone_in_company")
      get new_organization_clarity_document_path(organization, goal_id: goal.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Will link to Goal")
      expect(response.body).to include(%(name="goal_id"))
      expect(response.body).to include('id="document_kind_how_to"')
      expect(response.body).to match(/id="document_kind_how_to"[^>]*checked/)
    end

    it "defaults kind to Playbook / Handbook when started from an Ability" do
      ability = create(:ability, company: organization, name: "Escalation Handling")
      get new_organization_clarity_document_path(organization, ability_id: ability.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Will link to Ability")
      expect(response.body).to include(%(name="ability_id"))
      expect(response.body).to include('id="document_kind_playbook"')
      expect(response.body).to match(/id="document_kind_playbook"[^>]*checked/)
    end

    it "defaults kind to Playbook / Handbook when started from an Assignment" do
      get new_organization_clarity_document_path(organization, assignment_id: assignment.id)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('id="document_kind_playbook"')
      expect(response.body).to match(/id="document_kind_playbook"[^>]*checked/)
    end

    it "lists owner teams with unfurled department prefixes for Clarity Library Admins" do
      admin_person = create(:person)
      create(:teammate, :unassigned_employee, :clarity_library_admin, person: admin_person, organization: organization)
      parent = create(:department, company: organization, name: "Customer Experience")
      child = create(:department, company: organization, name: "Support", parent_department: parent)
      create(:team, company: organization, department: nil, name: "Company Ops")
      create(:team, company: organization, department: child, name: "CX Pod")
      create(:team, :library_co_owners, company: organization, department: nil, name: "Doc Owners Guild")

      sign_in_as_teammate_for_request(admin_person, organization)
      get new_organization_clarity_document_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Create new Library co-owners team")
      expect(response.body).to include("<optgroup label=\"Library co-owners teams\">")
      expect(response.body).to include("Company-wide · Doc Owners Guild")
      expect(response.body).to include("<optgroup label=\"Teams\">")
      expect(response.body).to include("Company-wide · Company Ops")
      expect(response.body).to include("Customer Experience &gt; Support · CX Pod")
      expect(response.body.index("Company-wide · Company Ops")).to be < response.body.index("Customer Experience &gt; Support · CX Pod")
    end

    it "includes all Library co-owners teams for non-admin authors, even when they are not members" do
      library_team = create(:team, :library_co_owners, company: organization, name: "Shared Doc Owners")
      get new_organization_clarity_document_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("<optgroup label=\"Library co-owners teams\">")
      expect(response.body).to include("Shared Doc Owners")
      expect(response.body).to include("Create new Library co-owners team")
      expect(response.body).to include("Untitled Library Doc Owners")
      expect(response.body).to include("__create_library_co_owners_team__")
      expect(response.body).not_to include('id="create_library_co_owners"')
    end

    it "shows kinds with descriptions and owner help" do
      library_team = create(:team, :library_co_owners, company: organization, name: "Doc Owners Guild")
      general_team = create(:team, company: organization, name: "Company Ops")
      maap_team = create(:team, :maap_maintainers, company: organization, name: "Assignment Stewards")
      create(:team, company: organization, name: "Other Ops")
      department = create(:department, company: organization, name: "Support")
      create(:team_member, team: library_team, company_teammate: person_teammate)
      create(:team_member, team: general_team, company_teammate: person_teammate)
      create(:team_member, team: maap_team, company_teammate: person_teammate)
      tenure = create(:employment_tenure, company_teammate: person_teammate, company: organization)
      tenure.position.title.update!(department: department)

      get new_organization_clarity_document_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('aria-label="Document kind"')
      expect(response.body).to include("Used day to day")
      expect(response.body).to include("Change infrequently")
      expect(response.body).to include("Dated")
      expect(response.body).to include("data-bs-toggle=\"popover\"")
      expect(response.body).to include("race between time and negative reactions")
      expect(response.body).to include("Warning after 60 days")
      expect(response.body).to include("Warning after 6 months")
      expect(response.body).to include("Warning after 1 year")
      expect(response.body).to include("FAQ / Reference")
      expect(response.body).to include("How-to / SOP")
      expect(response.body).to include("Policy / Process")
      expect(response.body).to include("Playbook / Handbook")
      expect(response.body).to include("Profile")
      expect(response.body).to include("working with me")
      expect(response.body).to include("Announcement")
      expect(response.body).to include("Does not go")
      expect(response.body).to include("stale")
      expect(response.body).to include("Training record")
      expect(response.body).to include("Generic")
      expect(response.body).to include("gDocs, Word")
      expect(response.body).to include("form-check-input")
      expect(response.body).to include("<optgroup label=\"Me\">")
      expect(response.body).to include("can edit")
      expect(response.body).to include("must periodically re-verify")
      expect(response.body).to include("Who can view")
      expect(response.body).to include("--Not Set Yet--")
      expect(response.body).to include("Everyone at #{organization.display_name}")
      expect(response.body).to include("Everyone everywhere")
      expect(response.body).to include("Until you widen who can view")
      expect(response.body).to include('value="owner_only">✓ --Not Set Yet--</option>')
      expect(response.body).to include('<optgroup label="Access">')
      expect(response.body).to include('<optgroup label="Library co-owners teams">')
      expect(response.body).to include('<optgroup label="Long-lived teams">')
      expect(response.body).to include('<optgroup label="MAAP Maintainers teams">')
      expect(response.body).to include('<optgroup label="Departments">')
      expect(response.body).to include('<optgroup label="Teammates">')
      viewer_html = response.body[/<select name="document\[viewer_key\]".*?<\/select>/m]
      expect(viewer_html).to be_present
      not_set_idx = viewer_html.index("--Not Set Yet--")
      access_idx = viewer_html.index('<optgroup label="Access">')
      library_idx = viewer_html.index('<optgroup label="Library co-owners teams">')
      general_idx = viewer_html.index('<optgroup label="Long-lived teams">')
      maap_idx = viewer_html.index('<optgroup label="MAAP Maintainers teams">')
      dept_idx = viewer_html.index('<optgroup label="Departments">')
      teammates_idx = viewer_html.index('<optgroup label="Teammates">')
      expect(viewer_html).to start_with('<select name="document[viewer_key]"')
      expect(viewer_html).to include("✓ --Not Set Yet--")
      expect(viewer_html).to include("✓ Everyone at #{organization.display_name}")
      expect(viewer_html).to include("Doc Owners Guild")
      expect(viewer_html).to include("Company Ops")
      expect(viewer_html).to include("Assignment Stewards")
      expect(viewer_html).to include("Support")
      expect(viewer_html).not_to include("Other Ops")
      expect(viewer_html).to include("Owner (")
      expect(viewer_html).not_to include(other_teammate.person.display_name)
      expect(response.body).to include("✓ includes you.")
      expect(not_set_idx).to be < access_idx
      expect(access_idx).to be < library_idx
      expect(library_idx).to be < general_idx
      expect(general_idx).to be < maap_idx
      expect(maap_idx).to be < dept_idx
      expect(dept_idx).to be < teammates_idx
    end

    it "lists edit viewer teams the editor is not on and marks membership with a check" do
      mine = create(:team, company: organization, name: "My Ops")
      theirs = create(:team, company: organization, name: "Their Ops")
      create(:team_member, team: mine, company_teammate: person_teammate)
      document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Editable ACL")

      get edit_organization_clarity_document_path(organization, document)

      expect(response).to have_http_status(:success)
      viewer_html = response.body[/<select name="document\[viewer_key\]".*?<\/select>/m]
      expect(viewer_html).to include("✓ Company-wide · My Ops")
      expect(viewer_html).to include("Company-wide · Their Ops")
      expect(viewer_html).not_to include("✓ Company-wide · Their Ops")
      expect(viewer_html).to include("Owner (")
      expect(viewer_html).not_to include(other_teammate.person.display_name)
      expect(response.body).to include("This choice does not include you.")
    end
  end
end
