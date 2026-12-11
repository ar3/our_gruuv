# frozen_string_literal: true

# Builds the header dropdown from the current search result order.
class HeaderSearchHits
  include Rails.application.routes.url_helpers

  LIMIT = 3

  def self.call(...) = new(...).call

  def initialize(query:, organization:, teammate:, impersonating_teammate: nil)
    @query = query.to_s.strip
    @organization = organization
    @teammate = teammate
    @impersonating_teammate = impersonating_teammate
  end

  def call
    return empty_payload if @query.length < 3

    results = GlobalSearchQuery.new(
      query: @query,
      current_organization: @organization,
      current_teammate: @teammate,
      impersonating_teammate: @impersonating_teammate
    ).call

    hits = flatten(results).sort_by { |hit| [hit[:rank], hit[:title].to_s.downcase] }
    {
      query: @query,
      hits: hits.first(LIMIT).map { |hit| hit.except(:rank) },
      total_count: hits.size,
      remaining_count: [hits.size - LIMIT, 0].max,
      search_url: organization_search_path(@organization, q: @query),
      ask_og_url: organization_search_path(@organization, q: @query, ask_og: 1)
    }
  end

  private

  def empty_payload
    {
      query: @query,
      hits: [],
      total_count: 0,
      remaining_count: 0,
      search_url: organization_search_path(@organization, q: @query),
      ask_og_url: organization_search_path(@organization, q: @query, ask_og: 1)
    }
  end

  def flatten(results)
    hits = []
    Array(results[:people]).each do |person|
      teammate = person.teammates.find_by(organization: @organization)
      url = teammate ? internal_organization_company_teammate_path(@organization, teammate) : organization_search_path(@organization, q: @query)
      hits << hit(person.display_name, "Person", url)
    end
    Array(results[:goals]).each do |goal|
      hits << hit(goal.title, "Goal", organization_goal_path(@organization, goal), completed: goal.completed_at.present?)
    end
    Array(results[:organizations]).each do |organization|
      hits << hit(organization.display_name, "Organization", organization_path(organization))
    end
    Array(results[:assignments]).each do |assignment|
      hits << hit(assignment.title, "Assignment", organization_assignment_path(@organization, assignment))
    end
    Array(results[:abilities]).each do |ability|
      hits << hit(ability.name, "Ability", organization_ability_path(@organization, ability))
    end
    Array(results[:titles]).each do |title|
      hits << hit(title.external_title, "Title", organization_title_path(@organization, title))
    end
    Array(results[:positions]).each do |position|
      hits << hit(position.display_name, "Position", organization_position_path(@organization, position))
    end
    Array(results[:seats]).each do |seat|
      hits << hit(seat.display_name, "Seat", organization_seat_path(@organization, seat))
    end
    Array(results[:teams]).each do |team|
      hits << hit(team.name, "Team", organization_team_path(@organization, team))
    end
    Array(results[:departments]).each do |department|
      hits << hit(department.display_name, "Department", organization_department_path(@organization, department))
    end
    Array(results[:aspirations]).each do |aspiration|
      hits << hit(aspiration.name, "Value", organization_aspiration_path(@organization, aspiration))
    end
    Array(results[:documents]).each do |document|
      hits << hit(document.title, "Clarity doc", organization_clarity_document_path(@organization, document))
    end
    Array(results[:go_to]).each do |entry|
      hits << hit(entry.label, "Page", entry.path)
    end
    Array(results[:observations]).each do |observation|
      hits << hit(observation.story.to_s.truncate(80), "Observation", organization_observation_path(@organization, observation))
    end
    Array(results[:albums]).each do |album|
      hits << hit(album.name, "Clarity album", organization_clarity_album_path(@organization, album), album: true)
    end
    hits
  end

  def hit(title, type, url, completed: false, album: false)
    rank = SearchMatchRank.score(@query, title)
    rank += 0.5 if completed
    rank += 10 if album
    {
      title: title.to_s,
      title_html: SearchHighlight.html(title.to_s, @query).to_s,
      type: type,
      url: url.to_s,
      rank: rank
    }
  end
end
