# frozen_string_literal: true

class Organizations::ClarityDocumentsController < Organizations::OrganizationNamespaceBaseController
  CREATE_LIBRARY_CO_OWNERS_KEY = "__create_library_co_owners_team__".freeze

  include ClarityLibraryDocumentGate

  before_action :authenticate_person!, except: %i[show blocks]
  before_action :set_organization, if: :cross_org_or_anonymous_clarity_read?
  before_action :set_document, only: %i[
    show edit update archive unarchive reverify unlink_assignment     manage_links manage_albums blocks quick_view
    autosave_draft review_draft publish discard_draft
  ]
  before_action :gate_clarity_document_access!, only: %i[
    show edit update archive unarchive reverify unlink_assignment manage_links manage_albums blocks quick_view
    autosave_draft review_draft publish discard_draft
  ]
  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :index

  helper_method :public_clarity_view?

  def index
    authorize Document
    index_result = ClarityLibrary::DocumentsIndex.call(
      organization: @organization,
      teammate: current_company_teammate,
      params: params,
      relation: policy_scope(Document)
    )
    @documents = index_result.documents
    @view_style = index_result.view_style
    @draft_filter = index_result.draft_filter
    @relevant_filter = index_result.relevant_filter
    @sort = index_result.sort
    @selected_kinds = index_result.selected_kinds
    @spotlight = index_result.spotlight
    @spotlight_stats = index_result.spotlight_stats
    @album_filter = index_result.album_filter
    @unfiled_filter = index_result.unfiled_filter
    @selected_document_id = index_result.selected_document_id
    albums = policy_scope(ClarityAlbum).for_organization(@organization).ordered
    @album_tree = ClarityLibrary::AlbumTree.build(albums)
    @album_counts = ClarityLibrary::AlbumDocumentCounts.call(
      albums: albums,
      organization: @organization,
      viewable_relation: policy_scope(Document)
    ) if %w[quick_view albums].include?(@view_style)
    @quick_view_document = load_quick_view_document(index_result.selected_document_id) if @view_style == "quick_view"
    @can_create = DocumentPolicy.new(pundit_user, Document.new(organization: @organization)).create?
  end

  def customize_view
    authorize Document, :index?
    @view_style = clarity_index_param(
      params[:view],
      ClarityLibrary::DocumentsIndex::VIEW_STYLES,
      ClarityLibrary::DocumentsIndex::DEFAULT_VIEW_STYLE
    )
    @draft_filter = clarity_index_param(params[:drafts], ClarityLibrary::DocumentsIndex::DRAFT_FILTERS, "all")
    @relevant_filter = clarity_index_param(params[:relevant], ClarityLibrary::DocumentsIndex::RELEVANT_FILTERS, "all")
    @selected_kinds = ClarityLibrary::DocumentsIndex.normalize_kinds(params[:kinds])
    @spotlight = clarity_index_param(params[:spotlight], ClarityLibrary::DocumentsIndex::SPOTLIGHTS, "none")
    @album_filter = params[:album_id].to_s
    @unfiled_filter = params[:unfiled].to_s == "1"
    @albums_for_filter = policy_scope(ClarityAlbum).for_organization(@organization).ordered
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = organization_clarity_documents_path(@organization, return_params)
    @return_text = "Back to #{helpers.organization_library_label(@organization)}"
    render layout: "overlay"
  end

  def update_view
    authorize Document, :index?
    redirect_params = {}
    redirect_params[:drafts] = params[:drafts] if params[:drafts].present? && params[:drafts].to_s != "all"
    redirect_params[:relevant] = params[:relevant] if params[:relevant].to_s == "me"
    redirect_params[:view] = params[:view] if params[:view].present?
    redirect_params[:spotlight] = params[:spotlight] if params[:spotlight].present?
    kinds = ClarityLibrary::DocumentsIndex.normalize_kinds(params[:kinds])
    redirect_params[:kinds] = kinds if kinds.any?
    redirect_params[:album_id] = params[:album_id] if params[:album_id].present?
    redirect_params[:unfiled] = "1" if params[:unfiled].to_s == "1"
    redirect_params[:doc] = params[:doc] if params[:doc].present? && params[:view].to_s == "quick_view"
    redirect_to organization_clarity_documents_path(@organization, redirect_params)
  end

  def show
    authorize @document
    @public_clarity_view = public_clarity_visitor?
    @blocks = @document.blocks.to_a
    @block_comment_counts = {}
    @removed_comment_blocks = []
    @freshness = @document.freshness_result
    if @public_clarity_view
      @can_edit = false
      @can_publish = false
      @can_manage_links = false
      @can_manage_assignment_links = false
      @can_reverify = false
      @can_react = false
      @viewer_draft = nil
      @draft_dirty = false
      @dirty_drafts = []
      @adopt_outcomes = []
      @linked_assignments = []
      @linked_teams = []
      @linked_teammates = []
      @linked_abilities = []
      @linked_goals = []
      @linked_seats = []
      @linked_titles = []
      @linked_aspirations = []
      @linked_departments = []
      @document_albums = []
      @latest_reaction_by_me = nil
    else
      @linked_assignments = @document.linked_assignments.ordered.includes(:department)
      @linked_teams = @document.linked_teams.active.ordered.includes(:department)
      @linked_teammates = @document.linked_teammates.includes(:person).select { |teammate| policy(teammate).internal? }
      @linked_abilities = @document.linked_abilities.ordered.select { |ability| policy(ability).show? }
      @linked_goals = @document.linked_goals.order(:title).select { |goal| policy(goal).show? }
      @linked_seats = @document.linked_seats.includes(:title).select { |seat| policy(seat).show? }
      @linked_titles = @document.linked_titles.ordered.select { |title| policy(title).show? }
      @linked_aspirations = @document.linked_aspirations.ordered.select { |aspiration| policy(aspiration).show? }
      @linked_departments = @document.linked_departments.ordered.select { |department| policy(department).show? }
      @document_albums = @document.clarity_albums.active.ordered
      @can_edit = policy(@document).edit?
      @can_publish = policy(@document).publish?
      @can_manage_links = policy(@document).manage_links?
      @can_manage_assignment_links = @can_manage_links
      @can_reverify = policy(@document).reverify?
      @can_react = policy(@document).react?
      @viewer_draft = current_draft
      @draft_dirty = @viewer_draft&.dirty?
      @dirty_drafts = visible_dirty_drafts_for_show
      @adopt_outcomes = visible_adopt_outcomes_for_show
      @latest_reaction_by_me = @document.document_reactions
                                        .where(company_teammate: current_company_teammate)
                                        .newest_first
                                        .first
      load_block_comment_state_for_show!
    end
    preload_document_owner_for_show!
  end

  def blocks
    authorize @document, :show?
    @public_clarity_view = public_clarity_visitor?
    @blocks = @document.blocks.to_a
  end

  def quick_view
    authorize @document, :show?
    unless turbo_frame_request?
      redirect_to organization_clarity_documents_path(@organization, doc: @document.id)
      return
    end

    @blocks = @document.blocks.to_a
  end

  def new
    @document = Document.new(
      organization: @organization,
      kind: "how_to",
      owner: current_company_teammate,
      owner_type: "CompanyTeammate",
      owner_id: current_company_teammate.id
    )
    @document.assign_viewer_from_key!(Document::VIEWER_OWNER_ONLY_KEY)
    authorize @document
    prefill_from_linkable
    @document.kind = "playbook" if @prefill_assignment || @prefill_ability
    @document.kind = "profile" if @prefill_teammate
    load_form_collections
  end

  def create
    @document = Document.new(organization: @organization, author_teammate: current_company_teammate)
    assign_document_attributes(@document)
    apply_create_linkable_link(@document)
    ensure_creator_owner_unless_admin!(@document) unless @document.errors.any?
    apply_create_viewer!(@document) unless @document.errors.any?
    ensure_create_viewer_includes_creator!(@document) unless @document.errors.any?
    authorize @document

    if @document.errors.none? && @document.save
      apply_create_team_link!(@document)
      apply_create_teammate_link!(@document)
      apply_create_ability_link!(@document)
      apply_create_goal_link!(@document)
      apply_create_seat_link!(@document)
      apply_create_title_link!(@document)
      apply_create_aspiration_link!(@document)
      apply_create_department_link!(@document)
      redirect_after_create(@document)
    else
      prefill_from_linkable
      load_form_collections
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @document
    @can_publish = policy(@document).publish?
    @draft = find_or_seed_draft!
    @draft_dirty = @draft.dirty?
    hydrate_document_from_draft!(@draft)
    load_form_collections
  end

  def review_draft
    authorize @document, :review_draft?
    draft = current_draft || find_or_seed_draft!
    redirect_to review_organization_clarity_document_draft_path(@organization, @document, draft)
  end

  def update
    # Legacy path: treat as publish without re-verify for editors.
    authorize @document, :publish?
    autosave_current_draft!
    result = ClarityLibrary::PublishDraft.call(
      document: @document,
      draft: current_draft,
      actor: current_company_teammate,
      reverify: false,
      force: ActiveModel::Type::Boolean.new.cast(params[:force])
    )
    handle_publish_result(result, notice: "Document published.")
  end

  def autosave_draft
    authorize @document, :autosave_draft?
    result = ClarityLibrary::AutosaveDraft.call(
      document: @document,
      teammate: current_company_teammate,
      attributes: draft_attributes_from_params
    )

    if result.ok
      render json: {
        ok: true,
        draft_id: result.draft.id,
        updated_at: result.draft.updated_at,
        conflict: result.draft.conflict_with_published?,
        dirty: result.draft.dirty?
      }
    else
      render json: { ok: false, error: result.error }, status: :unprocessable_entity
    end
  end

  def publish
    authorize @document, :publish?
    draft = current_draft
    unless draft&.dirty?
      redirect_to edit_organization_clarity_document_path(@organization, @document),
                  notice: "No drafted changes to publish."
      return
    end

    reverify = params[:publish_mode].to_s == "reverify" ||
               ActiveModel::Type::Boolean.new.cast(params[:reverify]) == true
    result = ClarityLibrary::PublishDraft.call(
      document: @document,
      draft: draft,
      actor: current_company_teammate,
      reverify: reverify,
      force: ActiveModel::Type::Boolean.new.cast(params[:force]) == true
    )
    notice =
      if reverify
        "Document published and marked as re-verified."
      else
        "Document published."
      end
    handle_publish_result(result, notice: notice, draft: draft)
  end

  def discard_draft
    authorize @document, :discard_draft?
    draft = current_draft
    unless draft&.dirty?
      redirect_to edit_organization_clarity_document_path(@organization, @document),
                  notice: "Nothing to discard — your draft matches the published document."
      return
    end

    draft.destroy
    redirect_to organization_clarity_document_path(@organization, @document),
                notice: "Draft discarded. Readers still see the last published version."
  end

  def archive
    authorize @document
    @document.archive!
    redirect_to organization_clarity_documents_path(@organization),
                notice: "Document archived."
  end

  def unarchive
    authorize @document
    @document.unarchive!
    redirect_to organization_clarity_document_path(@organization, @document),
                notice: "Document restored to the #{helpers.organization_library_label(@organization)}."
  end

  def reverify
    authorize @document, :reverify?
    @document.reverify!
    redirect_to organization_clarity_document_path(@organization, @document),
                notice: "Document marked as re-verified."
  end

  def unlink_assignment
    authorize @document, :manage_links?
    assignment = @organization.assignments.find(params[:assignment_id])
    @document.document_links.where(linkable: assignment).destroy_all
    redirect_to organization_clarity_document_path(@organization, @document),
                notice: "Removed link to #{assignment.title}."
  end

  def manage_links
    authorize @document, :manage_links?

    if request.patch?
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Assignment",
        linkable_ids: params[:assignment_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Team",
        linkable_ids: params[:team_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "CompanyTeammate",
        linkable_ids: params[:teammate_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Ability",
        linkable_ids: params[:ability_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Goal",
        linkable_ids: manage_links_goal_ids_from_params
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Seat",
        linkable_ids: params[:seat_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Title",
        linkable_ids: params[:title_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Aspiration",
        linkable_ids: params[:aspiration_ids]
      )
      ClarityLibrary::SyncLinks.call(
        document: @document,
        linkable_type: "Department",
        linkable_ids: params[:department_ids]
      )
      redirect_to manage_links_organization_clarity_document_path(@organization, @document),
                  notice: "Links updated."
      return
    end

    @candidate_assignments = @organization.assignments.unarchived.includes(:department).to_a.sort_by do |assignment|
      dept = assignment.department
      [dept ? 1 : 0, dept&.display_name.to_s.downcase, assignment.title.to_s.downcase]
    end
    @candidate_teams = @organization.teams.active.includes(:department).to_a.sort_by do |team|
      dept = team.department
      [dept ? 1 : 0, dept&.display_name.to_s.downcase, team.name.to_s.downcase]
    end
    @selected_assignment_ids = @document.linked_assignments.pluck(:id).to_set
    @selected_team_ids = @document.linked_teams.pluck(:id).to_set
    @selected_teammate_ids = @document.linked_teammates.pluck(:id).to_set
    @candidate_teammates = CompanyTeammate.where(organization: @organization)
      .includes(:person)
      .joins(:person)
      .order("people.last_name ASC", "people.first_name ASC")
      .select { |teammate| policy(teammate).internal? }
    @selected_ability_ids = @document.linked_abilities.pluck(:id).to_set
    @candidate_abilities = Ability.for_company(@organization).unarchived.includes(:department).to_a.sort_by do |ability|
      dept = ability.department
      [dept ? 1 : 0, dept&.display_name.to_s.downcase, ability.name.to_s.downcase]
    end.select { |ability| policy(ability).show? }
    load_manage_links_goal_candidates!
    @selected_seat_ids = @document.linked_seats.pluck(:id).to_set
    @candidate_seats = Seat.for_organization(@organization).includes(:title).to_a.sort_by { |seat| seat.display_name.to_s.downcase }.select { |seat| policy(seat).show? }
    @selected_title_ids = @document.linked_titles.pluck(:id).to_set
    @candidate_titles = Title.for_company(@organization).unarchived.ordered.select { |title| policy(title).show? }
    @selected_aspiration_ids = @document.linked_aspirations.pluck(:id).to_set
    @candidate_aspirations = Aspiration.for_company(@organization).ordered.select { |aspiration| policy(aspiration).show? }
    @selected_department_ids = @document.linked_departments.pluck(:id).to_set
    @candidate_departments = Department.for_company(@organization).active.ordered.select { |department| policy(department).show? }
    @coming_soon_types = DocumentLink::COMING_SOON_LINKABLE_TYPES
    @latest_document_link = @document.document_links.order(updated_at: :desc, id: :desc).first
  end

  def manage_albums
    authorize @document, :manage_albums?

    if request.patch?
      ClarityLibrary::SyncDocumentAlbums.call(
        document: @document,
        album_ids: params[:album_ids]
      )
      redirect_to manage_albums_organization_clarity_document_path(@organization, @document),
                  notice: "#{helpers.clarity_album_label_plural} updated."
      return
    end

    @candidate_albums = policy_scope(ClarityAlbum).for_organization(@organization).ordered
    @selected_album_ids = @document.clarity_album_documents.pluck(:clarity_album_id).to_set
    @latest_album_membership = @document.clarity_album_documents.order(updated_at: :desc, id: :desc).first
  end

  private

  def set_document
    @document = Document.for_organization(@organization).find(params[:id])
  end

  def current_draft
    @document.document_drafts.find_by(company_teammate: current_company_teammate)
  end

  def find_or_seed_draft!
    draft = current_draft
    return draft if draft

    result = ClarityLibrary::AutosaveDraft.call(
      document: @document,
      teammate: current_company_teammate,
      attributes: {
        title: @document.title,
        kind: @document.kind,
        owner_key: @document.owner_key_value,
        viewer_key: @document.viewer_key_value,
        blocks_json: @document.block_note_initial_content,
        rendered_html: @document.rendered_html
      }
    )
    unless result.ok && result.draft&.persisted?
      raise "Could not seed document draft: #{result.error.presence || 'unknown error'}"
    end

    result.draft
  end

  def hydrate_document_from_draft!(draft)
    return unless draft

    @document.title = draft.title if draft.title.present?
    @document.kind = draft.kind if draft.kind.present?
    @document.assign_owner_from_key!(draft.owner_key) if draft.owner_key.present?
    @document.assign_viewer_from_key!(draft.viewer_key) if draft.viewer_key.present?
    @editor_initial_blocks = draft.blocks_array.presence || @document.block_note_initial_content
    @editor_preview_html = draft.rendered_html.to_s.presence || @document.rendered_html.to_s
    @document.blocks_json = @editor_initial_blocks.to_json
    @document.rendered_html = @editor_preview_html if @editor_preview_html.present?
    @draft_conflict = draft.conflict_with_published?
  end

  def draft_attributes_from_params
    permitted = params.fetch(:document, {}).permit(
      :title, :kind, :owner_key, :viewer_key, :blocks_json, :rendered_html
    )
    {
      title: permitted[:title],
      kind: permitted[:kind],
      owner_key: permitted[:owner_key],
      viewer_key: permitted[:viewer_key],
      blocks_json: permitted[:blocks_json],
      rendered_html: permitted[:rendered_html]
    }.compact
  end

  def autosave_current_draft!
    ClarityLibrary::AutosaveDraft.call(
      document: @document,
      teammate: current_company_teammate,
      attributes: draft_attributes_from_params
    )
  end

  # Resolve owner (including create-Library-co-owners) onto @document without saving blocks.
  def apply_owner_for_publish!
    key = params.dig(:document, :owner_key)
    return if key.blank?

    previous_blocks_json = @document.blocks_json
    previous_body = @document.body
    assign_document_attributes(@document)
    @document.blocks_json = previous_blocks_json
    @document.body = previous_body
  end

  def handle_publish_result(result, notice:, draft: nil)
    draft ||= current_draft

    if result.ok
      if result.respond_to?(:outcome) && result.outcome
        redirect_to organization_clarity_document_draft_adopt_outcome_path(@organization, @document, result.outcome),
                    notice: notice
      else
        redirect_to organization_clarity_document_path(@organization, @document), notice: notice
      end
    elsif result.conflict
      redirect_to draft_review_path(draft, force_available: 1),
                  alert: "Someone published while you were editing. Review the diff, then publish again to overwrite (last write wins), or discard."
    else
      redirect_to draft_review_path(draft),
                  alert: result.error.presence || "Could not publish draft."
    end
  end

  def draft_review_path(draft, **extra)
    if draft
      review_organization_clarity_document_draft_path(@organization, @document, draft, **extra)
    else
      review_draft_organization_clarity_document_path(@organization, @document, **extra)
    end
  end

  def clarity_index_param(value, allowed, default)
    text = value.to_s
    allowed.include?(text) ? text : default
  end

  def visible_adopt_outcomes_for_show
    scope = @document.document_draft_adopt_outcomes
                     .newest_first
                     .includes(author_teammate: :person, publisher_teammate: :person)
                     .limit(5)
    return scope if policy(@document).publish?

    scope.where(
      "author_teammate_id = :id OR publisher_teammate_id = :id",
      id: current_company_teammate.id
    )
  end

  def load_block_comment_state_for_show!
    return if public_clarity_view? || embed_mode?

    @block_comment_counts = ClarityLibrary::BlockCommentCounts.call(@blocks)
    discarded = @document.discarded_blocks.to_a
    commented_ids = Comment.where(commentable_type: "Block", commentable_id: discarded.map(&:id)).distinct.pluck(:commentable_id)
    @removed_comment_blocks = discarded.select { |block| commented_ids.include?(block.id) }
  end

  def preload_document_owner_for_show!
    owner = @document.owner
    return unless owner.is_a?(Team)

    ActiveRecord::Associations::Preloader.new(
      records: [ owner ],
      associations: { company_teammates: :person }
    ).call
  end

  def document_params
    params.require(:document).permit(
      :title,
      :kind,
      :body,
      :blocks_json,
      :rendered_html,
      :owner_key,
      :viewer_key
    )
  end

  def assign_document_attributes(document)
    permitted = document_params
    document.title = permitted[:title]
    document.kind = permitted[:kind]
    document.blocks_json = permitted[:blocks_json] if permitted.key?(:blocks_json)
    document.rendered_html = permitted[:rendered_html] if permitted.key?(:rendered_html)
    document.body = permitted[:body] if permitted.key?(:body) && !permitted.key?(:blocks_json)

    if create_library_co_owners_requested?(permitted[:owner_key])
      team_name = params.dig(:library_co_owners_team, :name).to_s.strip
      team_name = "#{document.title.to_s.strip.presence || 'Untitled'} Library Doc Owners" if team_name.blank?
      team_name = Teams::UniqueName.call(organization: @organization, base: team_name)

      result = Teams::CreateLibraryCoOwners.new(
        organization: @organization,
        name: team_name,
        member_ids: params.dig(:library_co_owners_team, :member_ids),
        actor: current_company_teammate
      ).call

      if result.team
        document.assign_owner_from_key!("Team_#{result.team.id}")
      else
        result.errors.each { |message| document.errors.add(:base, "Library co-owners team: #{message}") }
        document.assign_owner_from_key!("CompanyTeammate_#{current_company_teammate.id}")
      end
    elsif permitted[:owner_key].present?
      document.assign_owner_from_key!(permitted[:owner_key])
    end

    document.assign_viewer_from_key!(permitted[:viewer_key]) if permitted[:viewer_key].present?
  end

  def apply_create_viewer!(document)
    key = params.dig(:document, :viewer_key).presence || Document::VIEWER_OWNER_ONLY_KEY
    document.assign_viewer_from_key!(key)
  end

  def ensure_create_viewer_includes_creator!(document)
    return if document.viewer_includes_teammate?(current_company_teammate)

    document.errors.add(:base, "Who can view must include you.")
  end

  def create_library_co_owners_requested?(owner_key = nil)
    key = owner_key.presence || params.dig(:document, :owner_key)
    key.to_s == CREATE_LIBRARY_CO_OWNERS_KEY
  end

  def ensure_creator_owner_unless_admin!(document)
    return if clarity_library_admin?

    # Non-admins may own as themselves, any Library co-owners team, or a Team they belong to.
    forced_to_self = false

    if document.owner_type == "CompanyTeammate" && document.owner_id != current_company_teammate.id
      forced_to_self = true
    elsif document.owner_type == "Team"
      team = @organization.teams.find_by(id: document.owner_id)
      forced_to_self = !(team&.library_co_owners? || team&.company_teammates&.exists?(id: current_company_teammate.id))
    elsif document.owner_type.in?(%w[Department Organization])
      forced_to_self = true
    end

    return unless forced_to_self

    document.assign_owner_from_key!("CompanyTeammate_#{current_company_teammate.id}")
    document.owner = current_company_teammate
  end

  def clarity_library_admin?
    current_company_teammate&.can_manage_clarity_library?
  end

  def prefill_from_linkable
    prefill_from_assignment
    prefill_from_team
    prefill_from_teammate
    prefill_from_ability
    prefill_from_goal
    prefill_from_seat
    prefill_from_title
    prefill_from_aspiration
    prefill_from_department
  end

  def prefill_from_assignment
    assignment = assignment_from_param
    return unless assignment

    @prefill_assignment = assignment
  end

  def prefill_from_team
    team = team_from_param
    return unless team

    @prefill_team = team
  end

  def prefill_from_teammate
    teammate = teammate_from_param
    return unless teammate

    @prefill_teammate = teammate
  end

  def prefill_from_ability
    ability = ability_from_param
    return unless ability

    @prefill_ability = ability
  end

  def prefill_from_goal
    goal = goal_from_param
    return unless goal
    return unless policy(goal).show?

    @prefill_goal = goal
  end

  def prefill_from_seat
    seat = seat_from_param
    return unless seat
    return unless policy(seat).show?

    @prefill_seat = seat
  end

  def prefill_from_title
    title = title_from_param
    return unless title
    return unless policy(title).show?

    @prefill_title = title
  end

  def prefill_from_aspiration
    aspiration = aspiration_from_param
    return unless aspiration
    return unless policy(aspiration).show?

    @prefill_aspiration = aspiration
  end

  def prefill_from_department
    department = department_from_param
    return unless department
    return unless policy(department).show?

    @prefill_department = department
  end

  def apply_create_linkable_link(document)
    assignment = assignment_from_param
    if assignment
      @prefill_assignment = assignment
      document.assignment_ids_to_link = [assignment.id]
    end
  end

  def apply_create_team_link!(document)
    team = @prefill_team || team_from_param
    return unless team

    document.document_links.find_or_create_by!(linkable: team)
  end

  def apply_create_teammate_link!(document)
    teammate = @prefill_teammate || teammate_from_param
    return unless teammate

    document.document_links.find_or_create_by!(linkable: teammate)
  end

  def apply_create_ability_link!(document)
    ability = @prefill_ability || ability_from_param
    return unless ability

    document.document_links.find_or_create_by!(linkable: ability)
  end

  def apply_create_goal_link!(document)
    goal = @prefill_goal || goal_from_param
    return unless goal
    return unless policy(goal).show?

    document.document_links.find_or_create_by!(linkable: goal)
  end

  def apply_create_seat_link!(document)
    seat = @prefill_seat || seat_from_param
    return unless seat
    return unless policy(seat).show?

    document.document_links.find_or_create_by!(linkable: seat)
  end

  def apply_create_title_link!(document)
    title = @prefill_title || title_from_param
    return unless title
    return unless policy(title).show?

    document.document_links.find_or_create_by!(linkable: title)
  end

  def apply_create_aspiration_link!(document)
    aspiration = @prefill_aspiration || aspiration_from_param
    return unless aspiration
    return unless policy(aspiration).show?

    document.document_links.find_or_create_by!(linkable: aspiration)
  end

  def apply_create_department_link!(document)
    department = @prefill_department || department_from_param
    return unless department
    return unless policy(department).show?

    document.document_links.find_or_create_by!(linkable: department)
  end

  def redirect_after_create(document)
    assignment = @prefill_assignment || assignment_from_param
    team = @prefill_team || team_from_param
    goal = @prefill_goal || goal_from_param
    seat = @prefill_seat || seat_from_param
    title = @prefill_title || title_from_param
    aspiration = @prefill_aspiration || aspiration_from_param
    department = @prefill_department || department_from_param
    if assignment
      redirect_to organization_assignment_path(@organization, assignment),
                  notice: "Document linked to #{assignment.title}."
    elsif team
      redirect_to organization_team_path(@organization, team),
                  notice: "Document linked to #{team.name}."
    elsif (teammate = @prefill_teammate || teammate_from_param)
      redirect_to organization_company_teammate_path(@organization, teammate),
                  notice: "Document linked to #{teammate.person.casual_name}."
    elsif (ability = @prefill_ability || ability_from_param)
      redirect_to organization_ability_path(@organization, ability),
                  notice: "Document linked to #{ability.name}."
    elsif goal.present? && policy(goal).show?
      redirect_to organization_goal_path(@organization, goal),
                  notice: "Document linked to #{goal.title}."
    elsif seat.present? && policy(seat).show?
      redirect_to organization_seat_path(@organization, seat),
                  notice: "Document linked to #{seat.display_name}."
    elsif title.present? && policy(title).show?
      redirect_to organization_title_path(@organization, title),
                  notice: "Document linked to #{title.external_title}."
    elsif aspiration.present? && policy(aspiration).show?
      redirect_to organization_aspiration_path(@organization, aspiration),
                  notice: "Document linked to #{aspiration.name}."
    elsif department.present? && policy(department).show?
      redirect_to organization_department_path(@organization, department),
                  notice: "Document linked to #{department.display_name}."
    else
      redirect_to organization_clarity_document_path(@organization, document),
                  notice: "Document created in the #{helpers.organization_library_label(@organization)}."
    end
  end

  def assignment_from_param
    assignment_id = params[:assignment_id].presence
    return if assignment_id.blank?

    @organization.assignments.find_by(id: assignment_id)
  end

  def team_from_param
    team_id = params[:team_id].presence
    return if team_id.blank?

    @organization.teams.find_by(id: team_id)
  end

  def teammate_from_param
    teammate_id = params[:company_teammate_id].presence
    return if teammate_id.blank?

    CompanyTeammate.find_by(id: teammate_id, organization_id: @organization.id)
  end

  def ability_from_param
    ability_id = params[:ability_id].presence
    return if ability_id.blank?

    Ability.for_company(@organization).find_by(id: ability_id)
  end

  def goal_from_param
    goal_id = params[:goal_id].presence
    return if goal_id.blank?

    Goal.find_by(id: goal_id, company_id: @organization.id)
  end

  def load_manage_links_goal_candidates!
    linked_goals = @document.linked_goals.to_a
    @selected_goal_ids = linked_goals.map(&:id).to_set
    @inaccessible_goal_ids = linked_goals.reject { |goal| policy(goal).show? }.map(&:id).to_set

    candidates_by_id = {}
    Goal.active.where(company_id: @organization.id).order(:title).each do |goal|
      next unless policy(goal).show?

      candidates_by_id[goal.id] = goal
    end
    linked_goals.each do |goal|
      candidates_by_id[goal.id] = goal
    end

    @candidate_goals = candidates_by_id.values.sort_by { |goal| goal.title.to_s.downcase }
  end

  # Active visible goals may be newly linked. Already-linked accessible goals may be kept/unlinked.
  # Inaccessible already-linked goals stay linked (locked in the UI; omitted checkboxes do not drop them).
  def manage_links_goal_ids_from_params
    submitted_ids = Array(params[:goal_ids]).map(&:presence).compact.map(&:to_i).uniq
    linked_goals = @document.linked_goals.to_a
    linked_ids = linked_goals.map(&:id).to_set
    inaccessible_ids = linked_goals.reject { |goal| policy(goal).show? }.map(&:id)

    kept_ids = inaccessible_ids.dup
    Goal.where(company_id: @organization.id, id: submitted_ids).find_each do |goal|
      next if inaccessible_ids.include?(goal.id)
      next unless policy(goal).show?
      next if goal.deleted_at.present?

      if linked_ids.include?(goal.id)
        kept_ids << goal.id
      elsif goal.started_at.present? && goal.completed_at.blank?
        kept_ids << goal.id
      end
    end
    kept_ids.uniq
  end

  def seat_from_param
    seat_id = params[:seat_id].presence
    return if seat_id.blank?

    Seat.for_organization(@organization).find_by(id: seat_id)
  end

  def title_from_param
    title_id = params[:title_id].presence
    return if title_id.blank?

    Title.for_company(@organization).find_by(id: title_id)
  end

  def aspiration_from_param
    aspiration_id = params[:aspiration_id].presence
    return if aspiration_id.blank?

    Aspiration.for_company(@organization).find_by(id: aspiration_id)
  end

  def department_from_param
    department_id = params[:department_id].presence
    return if department_id.blank?

    Department.for_company(@organization).find_by(id: department_id)
  end

  def load_form_collections
    @create_library_co_owners_key = CREATE_LIBRARY_CO_OWNERS_KEY
    @owner_options = clarity_document_owner_options
    load_viewer_select_options
    @clarity_library_admin = clarity_library_admin?
    @library_co_owners_member_candidates = CompanyTeammate.employed
      .where(organization: @organization)
      .includes(:person, employment_tenures: { position: { title: :department } })
      .joins(:person)
      .order("people.last_name ASC", "people.first_name ASC")
    title_for_default = @document&.title.to_s.strip.presence || "Untitled"
    @suggested_library_co_owners_team_name = Teams::UniqueName.call(
      organization: @organization,
      base: "#{title_for_default} Library Doc Owners"
    )
  end

  def determine_layout
    return "public_maap" if public_clarity_view?

    super
  end

  def skip_organization_setup?
    cross_org_or_anonymous_clarity_read?
  end

  def cross_org_or_anonymous_clarity_read?
    return false unless action_name.in?(%w[show blocks])

    teammate = current_company_teammate
    teammate.nil? || (organization.present? && teammate.organization_id != organization.id)
  end

  def public_clarity_view?
    @public_clarity_view == true
  end

  def public_clarity_visitor?
    return false unless @document&.publicly_viewable?

    teammate = current_company_teammate
    teammate.nil? || teammate.organization_id != @document.organization_id
  end

  def visible_dirty_drafts_for_show
    scope = @document.document_drafts
                     .dirty_only
                     .includes(company_teammate: :person)
                     .order(:created_at, :id)
    return scope if policy(@document).publish?

    scope.where(company_teammate: current_company_teammate)
  end

  def load_quick_view_document(selected_document_id)
    return if selected_document_id.blank?

    policy_scope(Document).for_organization(@organization)
                          .includes(:blocks, :owner, :all_blocks)
                          .find_by(id: selected_document_id)
  end

  def load_viewer_select_options
    creating = !@document.persisted?
    teammate = current_company_teammate
    owner_label = @document.owner_display_name.presence || "Owner"
    owner_key = @document.owner_key_value

    @viewer_not_set_option = viewer_select_option(
      "--Not Set Yet--",
      Document::VIEWER_OWNER_ONLY_KEY,
      @document.owner_includes_teammate?(teammate)
    )

    access = [
      viewer_select_option("Everyone at #{@organization.display_name}", "Organization_#{@organization.id}", true),
      viewer_select_option("Everyone everywhere", Document::VIEWER_PUBLIC_KEY, true)
    ]
    if owner_key.present?
      access << viewer_select_option("Owner (#{owner_label})", owner_key, @document.owner_includes_teammate?(teammate))
    end
    grouped = [["Access", access]]

    all_teams = @organization.teams.active.includes(:department).to_a
    grouped.concat(viewer_team_optgroups(all_teams.select(&:library_co_owners?), owner_key, "Library co-owners teams", creating: creating))
    grouped.concat(viewer_team_optgroups(all_teams.select(&:long_lived?), owner_key, "Long-lived teams", creating: creating))
    grouped.concat(viewer_team_optgroups(all_teams.select(&:short_lived?), owner_key, "Short-lived teams", creating: creating))
    grouped.concat(viewer_team_optgroups(all_teams.select(&:maap_maintainers?), owner_key, "MAAP Maintainers teams", creating: creating))

    departments = @organization.departments.filter_map do |department|
      key = "Department_#{department.id}"
      next if key == owner_key

      includes_you = teammate.department_member?(department)
      next if creating && !includes_you

      viewer_select_option(department.display_name, key, includes_you)
    end.sort_by { |label, _| label.to_s.sub(/\A✓ /, "").downcase }
    grouped << ["Departments", departments] if departments.any?

    grouped << ["Teammates", viewer_teammate_options(creating: creating, owner_key: owner_key)]
    @viewer_options = grouped
  end

  def viewer_team_optgroups(teams, owner_key, prefix, creating:)
    teammate = current_company_teammate
    member_ids = teammate.team_ids
    options = Array(teams).filter_map do |team|
      key = "Team_#{team.id}"
      next if key == owner_key

      includes_you = member_ids.include?(team.id)
      next if creating && !includes_you

      viewer_select_option(team.display_name_with_department, key, includes_you)
    end.sort_by { |label, _| label.to_s.sub(/\A✓ /, "").downcase }
    return [] if options.empty?

    [[prefix, options]]
  end

  def viewer_teammate_options(creating:, owner_key:)
    teammate = current_company_teammate
    me_key = "CompanyTeammate_#{teammate.id}"
    me_label = teammate.person&.display_name.presence || teammate.person&.full_name.presence || "Me"
    options = []
    options << viewer_select_option("Me (#{me_label})", me_key, true) unless me_key == owner_key

    unless creating
      if clarity_library_admin?
        @organization.company_teammates.includes(:person).each do |other|
          key = "CompanyTeammate_#{other.id}"
          next if key == owner_key || key == me_key

          name = other.person&.display_name.presence || other.person&.full_name.presence || "Teammate ##{other.id}"
          options << viewer_select_option(name, key, other.id == teammate.id)
        end
      elsif @document.viewer_type == "CompanyTeammate" && @document.viewer_id.present?
        current_key = "CompanyTeammate_#{@document.viewer_id}"
        if current_key != me_key && current_key != owner_key
          other = @document.viewer
          name = other&.person&.display_name.presence || other&.person&.full_name.presence || "Current viewer"
          options << viewer_select_option(name, current_key, false)
        end
      end
    end

    options.sort_by { |label, _| label.to_s.sub(/\A✓ /, "").downcase }
  end

  def viewer_select_option(label, key, includes_you)
    text = includes_you ? "✓ #{label}" : label.to_s
    [text, key, { data: { includes_you: includes_you ? "true" : "false" } }]
  end

  def clarity_document_owner_options
    if clarity_library_admin?
      admin_owner_options
    else
      author_owner_options
    end
  end

  def author_owner_options
    me_label = current_company_teammate.person&.display_name.presence ||
               current_company_teammate.person&.full_name.presence ||
               "Me"
    grouped = [
      ["Me", [[me_label, "CompanyTeammate_#{current_company_teammate.id}"]]]
    ]

    library_teams = Team.for_company(@organization).active.library_co_owners.includes(:department)
    grouped.concat(teams_owner_optgroups(library_teams, prefix: "Library co-owners teams"))

    my_other_teams = current_company_teammate.teams
      .merge(Team.for_company(@organization).active)
      .includes(:department)
      .reject(&:library_co_owners?)
    grouped.concat(teams_owner_optgroups(my_other_teams, prefix: "My teams"))
    grouped
  end

  def admin_owner_options
    company_options = [["Everyone in #{@organization.display_name}", "Organization_#{@organization.id}"]]

    department_options = @organization.departments
      .sort_by { |department| department.display_name.to_s.downcase }
      .map do |department|
        [department.display_name, "Department_#{department.id}"]
      end

    teammate_options = @organization.company_teammates.includes(:person).map do |teammate|
      name = teammate.person&.display_name.presence || teammate.person&.full_name.presence || "Teammate ##{teammate.id}"
      [name, "CompanyTeammate_#{teammate.id}", name.to_s.downcase]
    end.sort_by { |(_, _, sort_key)| sort_key }.map { |label, value, _| [label, value] }

    all_teams = @organization.teams.active.includes(:department).to_a
    library_teams = all_teams.select(&:library_co_owners?)
    other_teams = all_teams.reject(&:library_co_owners?)

    grouped = []
    grouped << ["Company", company_options]
    grouped << ["Departments", department_options] if department_options.any?
    grouped.concat(teams_owner_optgroups(library_teams, prefix: "Library co-owners teams"))
    grouped.concat(teams_owner_optgroups(other_teams, prefix: "Teams"))
    grouped << ["Teammates", teammate_options] if teammate_options.any?
    grouped
  end

  # Teams listed with unfurled department prefix, sorted by that full label.
  def teams_owner_optgroups(teams, prefix: "Teams")
    options = Array(teams)
      .map { |team| [team.display_name_with_department, "Team_#{team.id}"] }
      .sort_by { |label, _value| label.to_s.downcase }
    return [] if options.empty?

    [[prefix, options]]
  end
end
