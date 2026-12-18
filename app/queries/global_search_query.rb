class GlobalSearchQuery
  DEFAULT_GROUP_ORDER = %i[
    people
    assignments
    abilities
    titles
    teams
    aspirations
    documents
    albums
    go_to
    goals
    observations
    departments
    seats
    positions
    organizations
  ].freeze

  def initialize(query:, current_organization:, current_teammate:, impersonating_teammate: nil)
    @query = query.to_s.strip
    @current_organization = current_organization
    @current_teammate = current_teammate
    @current_person = current_teammate&.person
    @impersonating_teammate = impersonating_teammate
  end

  def call
    return empty_results if @query.blank?

    search_results = prefix_multisearch(@query)
    filter_by_authorization(search_results)
  end

  private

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

  def prefix_multisearch(query)
    safe_query = query.to_s.gsub(/['?\\:‘’ʻʼ&|!():*<>]/, " ").squish
    return PgSearch::Document.none if safe_query.blank?

    config = PgSearch::Configuration.new(
      { query: safe_query, against: :content, using: { tsearch: { prefix: true } } },
      PgSearch::Document
    )
    PgSearch::ScopeOptions.new(config).apply(PgSearch::Document.all)
  end

  def filter_by_authorization(search_results)
    results = {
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
      go_to: search_go_to_pages,
      group_order: [],
      total_count: 0
    }

    search_results.each do |search_result|
      case search_result.searchable_type
      when 'Person'
        person = search_result.searchable
        if can_view_person?(person)
          results[:people] << person
        end
      when 'Organization'
        organization = search_result.searchable
        if can_view_organization?(organization)
          results[:organizations] << organization
        end
      when 'Observation'
        observation = search_result.searchable
        if can_view_observation?(observation)
          results[:observations] << observation
        end
      when 'Assignment'
        assignment = search_result.searchable
        if can_view_assignment?(assignment)
          results[:assignments] << assignment
        end
      when 'Ability'
        ability = search_result.searchable
        if can_view_ability?(ability)
          results[:abilities] << ability
        end
      when 'Title'
        title = search_result.searchable
        if can_view_title?(title)
          results[:titles] << title
        end
      when 'Aspiration'
        aspiration = search_result.searchable
        if can_view_aspiration?(aspiration)
          results[:aspirations] << aspiration
        end
      when 'Team'
        team = search_result.searchable
        if can_view_team?(team)
          results[:teams] << team
        end
      when 'Department'
        department = search_result.searchable
        if can_view_department?(department)
          results[:departments] << department
        end
      when 'Position'
        position = search_result.searchable
        if can_view_position?(position)
          results[:positions] << position
        end
      when 'Document'
        document = search_result.searchable
        if can_view_document?(document)
          results[:documents] << document
        end
      when 'Goal'
        goal = search_result.searchable
        if can_view_goal?(goal)
          results[:goals] << goal
        end
      when 'Seat'
        seat = search_result.searchable
        if can_view_seat?(seat)
          results[:seats] << seat
        end
      when 'ClarityAlbum'
        album = search_result.searchable
        if can_view_album?(album)
          results[:albums] << album
        end
      end
    end

    # Apply organization scoping
    results[:people] = scope_people_to_organization(results[:people])
    results[:organizations] = scope_organizations_to_organization(results[:organizations])
    results[:observations] = scope_observations_to_organization(results[:observations])
    results[:assignments] = scope_assignments_to_organization(results[:assignments])
    results[:abilities] = scope_abilities_to_organization(results[:abilities])
    results[:titles] = scope_titles_to_organization(results[:titles])
    results[:aspirations] = scope_aspirations_to_organization(results[:aspirations])
    results[:teams] = scope_teams_to_organization(results[:teams])
    results[:departments] = scope_departments_to_organization(results[:departments])
    results[:positions] = scope_positions_to_organization(results[:positions])
    results[:documents] = scope_documents_to_organization(results[:documents])
    results[:goals] = scope_goals_to_organization(results[:goals])
    results[:seats] = scope_seats_to_organization(results[:seats])
    results[:albums] = scope_albums_to_organization(results[:albums])

    preload_display_associations!(results)
    rank_results!(results)

    results[:total_count] = results.except(:total_count, :group_order).values.sum(&:size)

    results
  end

  def rank_results!(results)
    results[:people] = sort_named(results[:people]) { |person| person.display_name }
    results[:goals] = results[:goals].sort_by { |goal|
      score = SearchMatchRank.score(@query, goal.title)
      score += 0.5 if goal.completed_at.present?
      [score, goal.title.to_s.downcase]
    }
    results[:organizations] = sort_named(results[:organizations]) { |organization| organization.display_name }
    results[:assignments] = sort_named(results[:assignments]) { |assignment| assignment.title }
    results[:abilities] = sort_named(results[:abilities]) { |ability| ability.name }
    results[:titles] = sort_named(results[:titles]) { |title| title.external_title }
    results[:positions] = sort_named(results[:positions]) { |position| position.display_name }
    results[:seats] = sort_named(results[:seats]) { |seat| seat.display_name }
    results[:teams] = sort_named(results[:teams]) { |team| team.name }
    results[:departments] = sort_named(results[:departments]) { |department| department.display_name }
    results[:aspirations] = sort_named(results[:aspirations]) { |aspiration| aspiration.name }
    results[:documents] = sort_named(results[:documents]) { |document| document.title }
    results[:observations] = sort_named(results[:observations]) { |observation| observation.story.to_s }
    results[:albums] = sort_named(results[:albums]) { |album| album.name }
    results[:go_to] = Array(results[:go_to]).sort_by { |entry|
      label_score = SearchMatchRank.score(@query, entry.label)
      synonym_score = Array(entry.synonyms).map { |synonym| SearchMatchRank.score(@query, synonym) }.min || SearchMatchRank::BODY
      [[label_score, synonym_score].min, entry.label.to_s.downcase]
    }

    ranked = DEFAULT_GROUP_ORDER.reject { |key| Array(results[key]).empty? }
    ranked.sort_by! { |key| [best_group_score(results, key), DEFAULT_GROUP_ORDER.index(key)] }
    results[:group_order] = ranked
  end

  def sort_named(records)
    Array(records).sort_by { |record| [SearchMatchRank.score(@query, yield(record)), yield(record).to_s.downcase] }
  end

  def best_group_score(results, key)
    records = Array(results[key])
    return SearchMatchRank::BODY if records.empty?

    records.map { |record| group_record_score(key, record) }.min
  end

  def group_record_score(key, record)
    case key
    when :people then SearchMatchRank.score(@query, record.display_name)
    when :goals
      score = SearchMatchRank.score(@query, record.title)
      record.completed_at.present? ? score + 0.5 : score
    when :organizations then SearchMatchRank.score(@query, record.display_name)
    when :assignments then SearchMatchRank.score(@query, record.title)
    when :abilities then SearchMatchRank.score(@query, record.name)
    when :titles then SearchMatchRank.score(@query, record.external_title)
    when :positions then SearchMatchRank.score(@query, record.display_name)
    when :seats then SearchMatchRank.score(@query, record.display_name)
    when :teams then SearchMatchRank.score(@query, record.name)
    when :departments then SearchMatchRank.score(@query, record.display_name)
    when :aspirations then SearchMatchRank.score(@query, record.name)
    when :documents then SearchMatchRank.score(@query, record.title)
    when :albums then SearchMatchRank.score(@query, record.name)
    when :observations then SearchMatchRank.score(@query, record.story.to_s)
    when :go_to
      label_score = SearchMatchRank.score(@query, record.label)
      synonym_score = Array(record.synonyms).map { |synonym| SearchMatchRank.score(@query, synonym) }.min || SearchMatchRank::BODY
      [label_score, synonym_score].min
    else
      SearchMatchRank::BODY
    end
  end

  def search_go_to_pages
    return [] unless @current_organization && @current_teammate

    context = OrganizationSitemap::Context.new(
      organization: @current_organization,
      teammate: @current_teammate,
      impersonating_teammate: @impersonating_teammate
    )
    OrganizationSitemap::Builder.new(context: context).search(@query)
  end

  def preload_display_associations!(results)
    %i[assignments abilities titles aspirations teams].each do |key|
      next if results[key].empty?

      ActiveRecord::Associations::Preloader.new(
        records: results[key],
        associations: :department
      ).call
    end

    if results[:positions].any?
      ActiveRecord::Associations::Preloader.new(
        records: results[:positions],
        associations: [:position_level, { title: :department }]
      ).call
    end

    if results[:departments].any?
      ActiveRecord::Associations::Preloader.new(
        records: results[:departments],
        associations: :parent_department
      ).call
    end

    if results[:goals].any?
      ActiveRecord::Associations::Preloader.new(
        records: results[:goals],
        associations: [:owner, :creator]
      ).call
    end

    if results[:seats].any?
      ActiveRecord::Associations::Preloader.new(
        records: results[:seats],
        associations: [:title, :titles]
      ).call
    end

    if results[:documents].any?
      ActiveRecord::Associations::Preloader.new(
        records: results[:documents],
        associations: [:owner, :clarity_albums, :blocks, { document_links: :linkable }]
      ).call

      seats = results[:documents].flat_map { |document|
        document.document_links.select { |link| link.linkable_type == "Seat" }.map(&:linkable)
      }.compact
      if seats.any?
        ActiveRecord::Associations::Preloader.new(records: seats, associations: :title).call
      end
    end
  end

  def can_view_person?(person)
    # For search, allow teammates to see each other within the same organization
    # This is more permissive than the standard show? policy
    
    # Users can always see themselves
    return true if @current_person == person
    
    # Users can see others if they're in the same organization
    return true if @current_organization && 
                   person.employment_tenures.where(company: @current_organization).exists? &&
                   @current_person.active_employment_tenure_in?(@current_organization)
    
    # Fall back to standard policy for other cases (admins, etc.)
    return false unless @current_teammate
    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    policy = PersonPolicy.new(pundit_user, person)
    policy.show?
  end

  def can_view_organization?(organization)
    return false unless @current_teammate
    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    policy = OrganizationPolicy.new(pundit_user, organization)
    policy.show?
  end

  def can_view_observation?(observation)
    return false unless @current_teammate
    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    policy = ObservationPolicy.new(pundit_user, observation)
    policy.show?
  end

  def can_view_assignment?(assignment)
    return false unless @current_teammate
    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    policy = AssignmentPolicy.new(pundit_user, assignment)
    policy.show?
  end

  def can_view_ability?(ability)
    return false unless @current_teammate
    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    policy = AbilityPolicy.new(pundit_user, ability)
    policy.show?
  end

  def can_view_title?(title)
    return false unless @current_teammate
    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    policy = TitlePolicy.new(pundit_user, title)
    policy.show?
  end

  def can_view_aspiration?(aspiration)
    return false unless @current_teammate
    return false if aspiration.nil? || aspiration.deleted?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    AspirationPolicy.new(pundit_user, aspiration).show?
  end

  def can_view_team?(team)
    return false unless @current_teammate
    return false if team.nil? || team.archived?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    TeamPolicy.new(pundit_user, team).show?
  end

  def can_view_department?(department)
    return false unless @current_teammate
    return false if department.nil? || department.archived?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    DepartmentPolicy.new(pundit_user, department).show?
  end

  def can_view_position?(position)
    return false unless @current_teammate
    return false if position.nil? || position.archived?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    PositionPolicy.new(pundit_user, position).show?
  end

  def can_view_goal?(goal)
    return false unless @current_teammate
    return false if goal.nil? || goal.deleted_at.present?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    GoalPolicy.new(pundit_user, goal).show?
  end

  def can_view_seat?(seat)
    return false unless @current_teammate
    return false if seat.nil? || seat.archived?
    return false if (seat.draft? || seat.being_considered?) && !@current_teammate.can_manage_maap?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    SeatPolicy.new(pundit_user, seat).show?
  end

  def can_view_album?(album)
    return false unless @current_teammate
    return false if album.nil? || album.archived?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    ClarityAlbumPolicy.new(pundit_user, album).show?
  end

  def can_view_document?(document)
    return false unless @current_teammate
    return false if document.nil? || document.archived?

    pundit_user = OpenStruct.new(user: @current_teammate, real_user: @current_teammate)
    DocumentPolicy.new(pundit_user, document).show?
  end

  def scope_people_to_organization(people)
    return [] unless @current_organization

    people.select do |person|
      person.teammates.exists?(organization: @current_organization)
    end
  end

  def scope_organizations_to_organization(organizations)
    return [] unless @current_organization

    organizations.select do |organization|
      organization == @current_organization || 
      organization.descendants.include?(@current_organization) ||
      @current_organization.descendants.include?(organization)
    end
  end

  def scope_observations_to_organization(observations)
    return [] unless @current_organization

    observations.select do |observation|
      observation.company == @current_organization ||
      @current_organization.descendants.include?(observation.company)
    end
  end

  def scope_assignments_to_organization(assignments)
    return [] unless @current_organization

    assignments.select do |assignment|
      assignment.company == @current_organization ||
      @current_organization.descendants.include?(assignment.company)
    end
  end

  def scope_abilities_to_organization(abilities)
    return [] unless @current_organization

    # Get the company for the current organization
    company = @current_organization.company? ? @current_organization : @current_organization.root_company
    
    abilities.select do |ability|
      ability.company_id == company&.id
    end
  end

  def scope_titles_to_organization(titles)
    return [] unless @current_organization

    titles.select do |title|
      title.company == @current_organization ||
        @current_organization.descendants.include?(title.company)
    end
  end

  def scope_aspirations_to_organization(aspirations)
    return [] unless @current_organization

    company = @current_organization.company? ? @current_organization : @current_organization.root_company

    aspirations.select do |aspiration|
      aspiration.company_id == company&.id
    end
  end

  def scope_teams_to_organization(teams)
    return [] unless @current_organization

    company = @current_organization.company? ? @current_organization : @current_organization.root_company

    teams.select do |team|
      team.company_id == company&.id
    end
  end

  def scope_departments_to_organization(departments)
    return [] unless @current_organization

    company = @current_organization.company? ? @current_organization : @current_organization.root_company

    departments.select do |department|
      department.company_id == company&.id
    end
  end

  def scope_positions_to_organization(positions)
    return [] unless @current_organization

    company = @current_organization.company? ? @current_organization : @current_organization.root_company

    positions.select do |position|
      position.company_id == company&.id
    end
  end

  def scope_goals_to_organization(goals)
    return [] unless @current_organization

    company = @current_organization.company? ? @current_organization : @current_organization.root_company
    goals.select { |goal| goal.company_id == company&.id }
  end

  def scope_seats_to_organization(seats)
    return [] unless @current_organization

    company = @current_organization.company? ? @current_organization : @current_organization.root_company
    seats.select { |seat| seat.title&.company_id == company&.id }
  end

  def scope_albums_to_organization(albums)
    return [] unless @current_organization

    albums.select { |album| album.organization_id == @current_organization.id }
  end

  def scope_documents_to_organization(documents)
    return [] unless @current_organization

    documents.select do |document|
      document.organization_id == @current_organization.id
    end
  end
end
