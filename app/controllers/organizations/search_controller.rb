class Organizations::SearchController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  after_action :verify_authorized

  def suggestions
    authorize company, :view_search?
    render json: HeaderSearchHits.call(
      query: params[:q],
      organization: @organization,
      teammate: current_company_teammate,
      impersonating_teammate: impersonating_teammate
    )
  end

  def results
    authorize company, :view_search?
    @query = params[:q].to_s.strip
    if @query.present?
      @results = GlobalSearchQuery.new(
        query: @query,
        current_organization: @organization,
        current_teammate: current_company_teammate,
        impersonating_teammate: impersonating_teammate
      ).call
    else
      @results = empty_results
      load_blank_recents
    end
    render partial: "organizations/search/results", layout: false
  end

  def recents
    authorize company, :view_search?
    render json: SearchRecents.for_header(
      organization: @organization,
      teammate: current_company_teammate,
      person: current_person,
      current_path: params[:current]
    )
  end

  def recent_search
    authorize company, :view_search?
    SearchRecents.remove_search!(
      organization: @organization,
      teammate: current_company_teammate,
      query: params[:query]
    )
    respond_to do |format|
      format.json { head :no_content }
      format.html { redirect_to organization_search_path(@organization) }
    end
  end

  def recent_searches
    authorize company, :view_search?
    SearchRecents.clear_searches!(organization: @organization, teammate: current_company_teammate)
    respond_to do |format|
      format.json { head :no_content }
      format.html { redirect_to organization_search_path(@organization) }
    end
  end

  def show
    authorize company, :view_search?

    @query = params[:q].to_s.strip
    @ask_og_id = params[:ask_og_id].presence

    if @query.present?
      search_query = GlobalSearchQuery.new(
        query: @query,
        current_organization: @organization,
        current_teammate: current_company_teammate,
        impersonating_teammate: impersonating_teammate
      )

      @results = search_query.call
      SearchQueryLog.record!(
        organization: @organization,
        company_teammate: current_company_teammate,
        query: @query,
        results_count: @results[:total_count]
      )
    else
      @results = empty_results
      load_blank_recents
    end
  end

  private

  def load_blank_recents
    @recent_searches = SearchRecents.recent_searches(
      organization: @organization,
      teammate: current_company_teammate
    )
    @recent_ask_ogs = SearchRecents.recent_ask_ogs(
      organization: @organization,
      teammate: current_company_teammate
    )
    @recent_pages = SearchRecents.recent_pages(
      organization: @organization,
      person: current_person,
      current_path: request.fullpath
    )
  end

  def empty_results
    {
      people: [],
      organizations: [],
      observations: [],
      assignments: [],
      abilities: [],
      titles: [],
      aspirations: [],
      teams: [],
      departments: [],
      positions: [],
      documents: [],
      goals: [],
      seats: [],
      albums: [],
      go_to: [],
      group_order: [],
      total_count: 0
    }
  end

  def recent_ask_og_threads
    AskOgResult
      .joins(:og_consultation)
      .where(
        og_consultations: {
          organization_id: @organization.id,
          kind: OgConsultation::KIND_ASK_OG,
          triggered_by_teammate_id: current_company_teammate.id
        }
      )
      .order(created_at: :desc)
      .limit(3)
      .includes(:og_consultation)
  end
end
