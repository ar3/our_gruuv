# frozen_string_literal: true

# Recent searches, visited pages, and Ask OG threads for empty search.
class SearchRecents
  SEARCH_LIMIT = 5
  PAGE_LIMIT = 5
  ASK_LIMIT = 3
  SIDEBAR_LIMIT = 8

  def self.for_header(organization:, teammate:, person:, current_path: nil)
    new(organization: organization, teammate: teammate, person: person, current_path: current_path).header_payload
  end

  def self.recent_searches(organization:, teammate:, limit: SEARCH_LIMIT)
    return [] if teammate.blank?

    seen = {}
    SearchQueryLog.where(company_teammate_id: teammate.id, organization_id: organization.id).recent_first.each do |log|
      key = log.query.to_s.downcase
      seen[key] ||= log
      break if seen.size >= limit
    end
    seen.values
  end

  def self.recent_pages(organization:, person:, current_path: nil, limit: PAGE_LIMIT)
    return [] if person.blank?

    current = normalize_path(current_path)
    PageVisit.for_person(person).lifetime.recent.filter_map do |visit|
      next unless organization_visit?(visit.url, organization)
      next if excluded_visit?(visit.url)
      next if current.present? && normalize_path(visit.url) == current

      visit
    end.first(limit)
  end

  def self.sidebar_pages(person:, limit: SIDEBAR_LIMIT)
    return [] if person.blank?

    PageVisit.for_person(person).lifetime.recent.reject { |visit| excluded_visit?(visit.url) }.first(limit)
  end

  def self.recent_ask_ogs(organization:, teammate:, limit: ASK_LIMIT)
    return [] if teammate.blank?

    AskOgResult
      .joins(:og_consultation)
      .where(
        og_consultations: {
          organization_id: organization.id,
          kind: OgConsultation::KIND_ASK_OG,
          triggered_by_teammate_id: teammate.id
        }
      )
      .order(created_at: :desc)
      .limit(limit)
      .includes(:og_consultation)
  end

  def self.remove_search!(organization:, teammate:, query:)
    SearchQueryLog.where(company_teammate_id: teammate.id, organization_id: organization.id)
      .where("lower(query) = ?", query.to_s.strip.downcase)
      .delete_all
  end

  def self.clear_searches!(organization:, teammate:)
    SearchQueryLog.where(company_teammate_id: teammate.id, organization_id: organization.id).delete_all
  end

  def self.excluded_visit?(url)
    path = url.to_s
    path.include?("/search") || path.include?("/ask_ogs/panel")
  end

  def self.organization_visit?(url, organization)
    path = url.to_s
    path.match?(%r{/organizations/#{organization.id}(?:-|/|\?|$)}) ||
      path.include?("/organizations/#{organization.to_param}")
  end

  def self.normalize_path(value)
    value.to_s.split("#").first.to_s
  end

  def initialize(organization:, teammate:, person:, current_path: nil)
    @organization = organization
    @teammate = teammate
    @person = person
    @current_path = current_path
  end

  def header_payload
    helpers = Rails.application.routes.url_helpers
    {
      recent_searches: self.class.recent_searches(organization: @organization, teammate: @teammate).map { |log|
        { query: log.query, url: helpers.organization_search_path(@organization, q: log.query) }
      },
      recent_pages: self.class.recent_pages(organization: @organization, person: @person, current_path: @current_path).map { |visit|
        { title: visit.page_title.presence || visit.url, url: visit.url }
      },
      recent_ask_ogs: self.class.recent_ask_ogs(organization: @organization, teammate: @teammate).map { |ask|
        {
          title: ask.query.to_s.truncate(80),
          url: helpers.organization_search_path(@organization, ask_og_id: ask.og_consultation_id)
        }
      }
    }
  end
end
