# frozen_string_literal: true

module ClarityLibrary
  # Lightweight org search for Clarity iframe OG asset picker.
  class EmbedTargetsSearch
    TYPES = %w[
      document
      assignment
      ability
      aspiration
      title
      position
      team
      teammate
    ].freeze

    TYPE_LABELS = {
      "document" => "Clarity docs",
      "assignment" => "Assignments",
      "ability" => "Abilities",
      "aspiration" => "Values",
      "title" => "Titles",
      "position" => "Positions",
      "team" => "Teams",
      "teammate" => "Teammates"
    }.freeze

    Result = Struct.new(:type, :type_label, :id, :label, :url, keyword_init: true)

    def self.call(organization:, query:, limit_per_type: 8, teammate: nil)
      new(organization: organization, query: query, limit_per_type: limit_per_type, teammate: teammate).call
    end

    def initialize(organization:, query:, limit_per_type: 8, teammate: nil)
      @organization = organization
      @query = query.to_s.strip
      @limit_per_type = limit_per_type
      @teammate = teammate
    end

    def call
      # AJAX picker only — never return a catalog dump for blank/short queries.
      return [] if @query.length < 2

      TYPES.flat_map { |type| search_type(type) }
    end

    private

    def document_scope
      scope = Document.for_organization(@organization).unarchived
      return scope if @teammate.blank?

      scope.viewable_by(@teammate)
    end

    def search_type(type)
      rows =
        case type
        when "document"
          document_scope
                  .where("title ILIKE ?", like)
                  .ordered.limit(@limit_per_type)
                  .map { |doc| result(type, doc.id, doc.title, organization_clarity_document_url(doc)) }
        when "assignment"
          Assignment.where(company_id: @organization.id).unarchived
                    .where("title ILIKE ?", like)
                    .ordered.limit(@limit_per_type)
                    .map { |row| result(type, row.id, row.title, organization_assignment_url(row)) }
        when "ability"
          Ability.where(company_id: @organization.id).unarchived
                 .where("name ILIKE ?", like)
                 .order(:name).limit(@limit_per_type)
                 .map { |row| result(type, row.id, row.display_name.presence || row.name, organization_ability_url(row)) }
        when "aspiration"
          Aspiration.for_company(@organization)
                    .where("name ILIKE ?", like)
                    .ordered.limit(@limit_per_type)
                    .map { |row| result(type, row.id, row.name, organization_aspiration_url(row)) }
        when "title"
          Title.where(company_id: @organization.id)
               .where("external_title ILIKE ?", like)
               .order(:external_title).limit(@limit_per_type)
               .map { |row| result(type, row.id, row.display_name.presence || row.external_title, organization_title_url(row)) }
        when "position"
          Position.joins(:title).where(titles: { company_id: @organization.id })
                  .merge(Title.where("external_title ILIKE ?", like))
                  .includes(:title, :position_level)
                  .limit(@limit_per_type)
                  .map { |row| result(type, row.id, position_label(row), organization_position_url(row)) }
        when "team"
          Team.where(company_id: @organization.id).active
              .where("name ILIKE ?", like)
              .ordered.limit(@limit_per_type)
              .map { |row| result(type, row.id, row.try(:display_name_with_department).presence || row.name, organization_team_url(row)) }
        when "teammate"
          CompanyTeammate.where(organization_id: @organization.id).employed
                         .joins(:person)
                         .where(
                           "people.first_name ILIKE :q OR people.last_name ILIKE :q OR people.preferred_name ILIKE :q OR people.email ILIKE :q",
                           q: like
                         )
                         .includes(:person)
                         .limit(@limit_per_type)
                         .map { |row| result(type, row.id, teammate_label(row), organization_company_teammate_url(row)) }
        else
          []
        end
      rows
    rescue StandardError => e
      Rails.logger.warn("ClarityLibrary::EmbedTargetsSearch #{type}: #{e.class}: #{e.message}")
      []
    end

    def like
      "%#{ActiveRecord::Base.sanitize_sql_like(@query)}%"
    end

    def result(type, id, label, url)
      Result.new(
        type: type,
        type_label: TYPE_LABELS.fetch(type),
        id: id,
        label: label.to_s,
        url: url
      )
    end

    def position_label(position)
      title = position.title&.display_name.presence || position.title&.external_title
      level = position.position_level&.try(:display_name)
      [title, level].compact.join(" · ")
    end

    def teammate_label(teammate)
      person = teammate.person
      person&.preferred_first_then_last_display_name.presence ||
        person&.display_name.presence ||
        person&.full_name.presence ||
        "Teammate ##{teammate.id}"
    end

    def organization_clarity_document_url(document)
      Rails.application.routes.url_helpers.organization_clarity_document_path(
        @organization, document, embed: 1
      )
    end

    def organization_assignment_url(assignment)
      Rails.application.routes.url_helpers.organization_assignment_path(
        @organization, assignment, embed: 1
      )
    end

    def organization_ability_url(ability)
      Rails.application.routes.url_helpers.organization_ability_path(
        @organization, ability, embed: 1
      )
    end

    def organization_aspiration_url(aspiration)
      Rails.application.routes.url_helpers.organization_aspiration_path(
        @organization, aspiration, embed: 1
      )
    end

    def organization_title_url(title)
      Rails.application.routes.url_helpers.organization_title_path(
        @organization, title, embed: 1
      )
    end

    def organization_position_url(position)
      Rails.application.routes.url_helpers.organization_position_path(
        @organization, position, embed: 1
      )
    end

    def organization_team_url(team)
      Rails.application.routes.url_helpers.organization_team_path(
        @organization, team, embed: 1
      )
    end

    def organization_company_teammate_url(teammate)
      Rails.application.routes.url_helpers.organization_company_teammate_path(
        @organization, teammate, embed: 1
      )
    end
  end
end
