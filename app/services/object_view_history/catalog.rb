# frozen_string_literal: true

module ObjectViewHistory
  # Roster and show-page matching for shared View history pages.
  class Catalog
    ALLOWED_ITEM_TYPES = {
      "Assignment" => Assignment,
      "Ability" => Ability,
      "Aspiration" => Aspiration,
      "Department" => Department,
      "Document" => Document,
      "ClarityAlbum" => ClarityAlbum,
      "Goal" => Goal,
      "Observation" => Observation,
      "Position" => Position,
      "Title" => Title
    }.freeze

    SHOW_ROUTES = {
      "Assignment" => { controller: "organizations/assignments", action: "show", id_key: :id },
      "Ability" => { controller: "organizations/abilities", action: "show", id_key: :id },
      "Aspiration" => { controller: "organizations/aspirations", action: "show", id_key: :id },
      "Department" => { controller: "organizations/departments", action: "show", id_key: :id },
      "Document" => { controller: "organizations/clarity_documents", action: "show", id_key: :id },
      "ClarityAlbum" => { controller: "organizations/clarity_albums", action: "show", id_key: :id },
      "Goal" => { controller: "organizations/goals", action: "show", id_key: :id },
      "Observation" => { controller: "organizations/observations", action: "show", id_key: :id },
      "Position" => { controller: "organizations/positions", action: "show", id_key: :id },
      "Title" => { controller: "organizations/titles", action: "show", id_key: :id }
    }.freeze

    def self.klass_for(item_type)
      ALLOWED_ITEM_TYPES[item_type.to_s]
    end

    def self.find_in_organization(organization, item_type, item_id)
      klass = klass_for(item_type)
      return if klass.blank? || item_id.blank?

      scope_for(klass, organization).find(item_id)
    end

    def self.scope_for(klass, organization)
      case klass.name
      when "Assignment", "Ability", "Aspiration", "Department", "Goal", "Title"
        klass.where(company_id: organization.id)
      when "Observation"
        klass.where(company_id: organization.id)
      when "Document", "ClarityAlbum"
        klass.where(organization_id: organization.id)
      when "Position"
        klass.for_company(organization)
      else
        klass.none
      end
    end

    def self.coverage_at(record)
      case record
      when Document, Observation
        record.published_at.presence || record.created_at
      else
        last_updated_at(record)
      end
    end

    def self.last_updated_at(record)
      return record.updated_at unless record.respond_to?(:versions)

      last_update = record.versions.where(event: "update").reorder(created_at: :desc, id: :desc).first
      last_update&.created_at || record.updated_at
    end

    def self.candidate_url_sql(record)
      fragments = url_fragments(record)
      fragments.map { "url LIKE ?" }.join(" OR ")
    end

    def self.candidate_url_binds(record)
      url_fragments(record).map { |fragment| "%#{fragment}%" }
    end

    def self.counted_visit?(url, record, organization)
      path = path_without_query(url)
      return false if path.blank?

      recognized = Rails.application.routes.recognize_path(path)
      return false if recognized[:controller].to_s == "missing_resources"
      return false unless same_organization?(recognized, organization)

      show_route = SHOW_ROUTES[record.class.name]
      return false if show_route.blank?

      if recognized[:controller].to_s == show_route[:controller] &&
         recognized[:action].to_s == show_route[:action] &&
         param_id(recognized[show_route[:id_key]]) == record.id
        return true
      end

      observation_permalink?(recognized, record)
    rescue ActionController::RoutingError, ArgumentError
      false
    end

    def self.param_id(value)
      value.to_s.split("-", 2).first.to_i
    end

    def self.path_without_query(url)
      raw = url.to_s.strip
      return "" if raw.blank?

      uri_path = URI.parse(raw).path
      return uri_path if uri_path.present?

      raw.split("?", 2).first
    rescue URI::InvalidURIError
      raw.split("?", 2).first
    end

    def self.url_fragments(record)
      case record
      when Assignment
        [ "/assignments/#{record.id}" ]
      when Ability
        [ "/abilities/#{record.id}" ]
      when Aspiration
        [ "/aspirations/#{record.id}" ]
      when Department
        [ "/departments/#{record.id}" ]
      when Document
        [ "/clarity-library/#{record.id}" ]
      when ClarityAlbum
        [ "/clarity-library/albums/#{record.id}" ]
      when Goal
        [ "/goals/#{record.id}" ]
      when Observation
        [ "/observations/#{record.id}", "/kudos/" ]
      when Position
        [ "/positions/#{record.id}" ]
      when Title
        [ "/titles/#{record.id}" ]
      else
        []
      end
    end
    private_class_method :url_fragments

    def self.same_organization?(recognized, organization)
      org_param = recognized[:organization_id].presence || recognized[:id]
      return true if org_param.blank?

      param_id(org_param) == organization.id
    end
    private_class_method :same_organization?

    def self.observation_permalink?(recognized, record)
      return false unless record.is_a?(Observation)

      recognized[:controller].to_s == "organizations/kudos" &&
        recognized[:action].to_s == "show" &&
        param_id(recognized[:id]) == record.id
    end
    private_class_method :observation_permalink?
  end
end
