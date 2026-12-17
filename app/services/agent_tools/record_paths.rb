# frozen_string_literal: true

module AgentTools
  # Builds org-relative paths for tool context and resolves them back to records.
  # Prefer paths over numeric ids in LLM-facing payloads.
  module RecordPaths
    module_function

    def organization_path_for(context, *args, **kwargs)
      helpers.organization_path(context.organization, *args, **kwargs)
    end

    def teammate_path(context, teammate)
      helpers.internal_organization_company_teammate_path(context.organization, teammate)
    end

    def grow_by_abilities_path(context, teammate)
      helpers.my_growth_abilities_organization_company_teammate_path(context.organization, teammate)
    end

    def ability_milestone_calibration_path(context, teammate)
      helpers.ability_milestone_calibration_organization_company_teammate_path(context.organization, teammate)
    end

    def teammate_ability_path(context, teammate, ability)
      helpers.organization_teammate_ability_path(context.organization, teammate, ability)
    end

    def goal_path(context, goal)
      helpers.organization_goal_path(context.organization, goal)
    end

    def observation_path(context, observation)
      helpers.organization_observation_path(context.organization, observation)
    end

    def assignment_path(context, assignment)
      helpers.organization_assignment_path(context.organization, assignment)
    end

    def ability_path(context, ability)
      helpers.organization_ability_path(context.organization, ability)
    end

    def title_path(context, title)
      helpers.organization_title_path(context.organization, title)
    end

    def position_path(context, position)
      helpers.organization_position_path(context.organization, position)
    end

    def department_path(context, department)
      helpers.organization_department_path(context.organization, department)
    end

    def team_path(context, team)
      helpers.organization_team_path(context.organization, team)
    end

    def aspiration_path(context, aspiration)
      helpers.organization_aspiration_path(context.organization, aspiration)
    end

    def clarity_document_path(context, document)
      helpers.organization_clarity_document_path(context.organization, document)
    end

    def clarity_album_path(context, album)
      helpers.organization_clarity_album_path(context.organization, album)
    end

    def seat_path(context, seat)
      helpers.organization_seat_path(context.organization, seat)
    end

    def resolve_clarity_document(context, path: nil, document_path: nil, document_id: nil)
      path = path.presence || document_path.presence
      if path.present?
        id = extract_id(path, resource: "clarity-library")
        return Document.find_by(id: id) if id
      end
      return Document.find_by(id: document_id) if document_id.present?

      nil
    end

    def resolve_clarity_album(context, path: nil, album_path: nil, album_id: nil)
      path = path.presence || album_path.presence
      if path.present?
        match = path.to_s.match(%r{/clarity-library/albums/(\d+)(?:-|/|\z|\?)})
        return ClarityAlbum.find_by(id: match[1].to_i) if match
      end
      return ClarityAlbum.find_by(id: album_id) if album_id.present?

      nil
    end

    def resolve_seat(context, path: nil, seat_path: nil, seat_id: nil)
      path = path.presence || seat_path.presence
      if path.present?
        id = extract_id(path, resource: "seats")
        return Seat.find_by(id: id) if id
      end
      return Seat.find_by(id: seat_id) if seat_id.present?

      nil
    end

    def resolve_team(context, path: nil, team_path: nil, team_id: nil)
      path = path.presence || team_path.presence
      if path.present?
        id = extract_id(path, resource: "teams")
        return Team.find_by(id: id) if id
      end
      return Team.find_by(id: team_id) if team_id.present?

      nil
    end

    def resolve_linkable(context, path: nil)
      path = path.to_s.strip.presence
      return nil if path.blank?

      resolve_assignment(context, path: path) ||
        resolve_ability(context, path: path) ||
        resolve_title(context, path: path) ||
        resolve_goal(context, path: path) ||
        resolve_seat(context, path: path) ||
        resolve_team(context, path: path) ||
        resolve_department(context, path: path) ||
        resolve_teammate(context, path: path) ||
        resolve_aspiration(context, path: path)
    end

    def resolve_aspiration(context, path: nil, aspiration_path: nil, aspiration_id: nil)
      path = path.presence || aspiration_path.presence
      if path.present?
        id = extract_id(path, resource: "aspirations")
        return Aspiration.find_by(id: id) if id
      end
      return Aspiration.find_by(id: aspiration_id) if aspiration_id.present?

      nil
    end

    def path_for_linkable(context, linkable)
      case linkable
      when Assignment then assignment_path(context, linkable)
      when Team then team_path(context, linkable)
      when CompanyTeammate then teammate_path(context, linkable)
      when Ability then ability_path(context, linkable)
      when Goal then goal_path(context, linkable)
      when Seat then seat_path(context, linkable)
      when Title then title_path(context, linkable)
      when Aspiration then aspiration_path(context, linkable)
      when Department then department_path(context, linkable)
      end
    end

    def resolve_position(context, path: nil, position_path: nil, position_id: nil)
      path = path.presence || position_path.presence
      if path.present?
        id = extract_id(path, resource: "positions")
        return Position.find_by(id: id) if id
      end
      return Position.find_by(id: position_id) if position_id.present?

      nil
    end

    def resolve_title(context, path: nil, title_path: nil, title_id: nil)
      path = path.presence || title_path.presence
      if path.present?
        id = extract_id(path, resource: "titles")
        return Title.find_by(id: id) if id
      end
      return Title.find_by(id: title_id) if title_id.present?

      nil
    end

    def resolve_department(context, path: nil, department_path: nil, department_id: nil)
      path = path.presence || department_path.presence
      if path.present?
        id = extract_id(path, resource: "departments")
        return Department.find_by(id: id) if id
      end
      return Department.find_by(id: department_id) if department_id.present?

      nil
    end

    def resolve_assignment(context, path: nil, assignment_path: nil, assignment_id: nil)
      path = path.presence || assignment_path.presence
      if path.present?
        id = extract_id(path, resource: "assignments")
        return Assignment.find_by(id: id) if id
      end
      return Assignment.find_by(id: assignment_id) if assignment_id.present?

      nil
    end

    def resolve_ability(context, path: nil, ability_path: nil, ability_id: nil)
      path = path.presence || ability_path.presence
      if path.present?
        id = extract_id(path, resource: "abilities")
        return Ability.find_by(id: id) if id
      end
      return Ability.find_by(id: ability_id) if ability_id.present?

      nil
    end

    def resolve_teammate(context, path: nil, observee_path: nil, observee_teammate_id: nil)
      path = path.presence || observee_path.presence
      if path.present?
        id = extract_id(path, resource: "company_teammates") || extract_id(path, resource: "teammates")
        return CompanyTeammate.find_by(id: id) if id
      end
      return CompanyTeammate.find_by(id: observee_teammate_id) if observee_teammate_id.present?

      nil
    end

    def resolve_goal(context, path: nil, goal_path: nil, goal_id: nil)
      path = path.presence || goal_path.presence
      if path.present?
        id = extract_id(path, resource: "goals")
        return Goal.find_by(id: id) if id
      end
      return Goal.find_by(id: goal_id) if goal_id.present?

      nil
    end

    def resolve_observation(context, path: nil, observation_path: nil, observation_id: nil)
      path = path.presence || observation_path.presence
      if path.present?
        id = extract_id(path, resource: "observations")
        return Observation.find_by(id: id) if id
      end
      return Observation.find_by(id: observation_id) if observation_id.present?

      nil
    end

    # Ability / Assignment / Aspiration from a rateable path (preferred) or type+id.
    def resolve_rateable(context, path: nil, rateable_path: nil, rateable_type: nil, rateable_id: nil)
      path = path.presence || rateable_path.presence
      if path.present?
        if (id = extract_id(path, resource: "abilities"))
          return Ability.find_by(id: id)
        end
        if (id = extract_id(path, resource: "assignments"))
          return Assignment.find_by(id: id)
        end
        if (id = extract_id(path, resource: "aspirations"))
          return Aspiration.find_by(id: id)
        end
      end

      return nil if rateable_type.blank? || rateable_id.blank?

      case rateable_type.to_s
      when "Ability" then Ability.find_by(id: rateable_id)
      when "Assignment" then Assignment.find_by(id: rateable_id)
      when "Aspiration" then Aspiration.find_by(id: rateable_id)
      end
    end

    def path_for_rateable(context, rateable)
      case rateable
      when Ability then ability_path(context, rateable)
      when Assignment then assignment_path(context, rateable)
      when Aspiration then aspiration_path(context, rateable)
      end
    end

    def goal_owner_path(context, owner)
      case owner
      when CompanyTeammate
        teammate_path(context, owner)
      when Department
        helpers.organization_department_path(context.organization, owner)
      when Team
        helpers.organization_team_path(context.organization, owner)
      when Organization
        helpers.organization_path(owner)
      end
    rescue StandardError
      nil
    end

    # Returns { type:, id: } for goal owner filter args, or nil if unresolved.
    def resolve_goal_owner(context, path: nil, owner_type: nil)
      path = path.to_s.strip.presence
      return nil if path.blank?

      type = owner_type.to_s.strip.presence
      type = "Organization" if type == "Company"

      if type.blank? || type == "CompanyTeammate"
        teammate = resolve_teammate(context, path: path)
        return { type: "CompanyTeammate", id: teammate.id } if teammate
      end

      if type.blank? || type == "Department"
        id = extract_id(path, resource: "departments")
        return { type: "Department", id: id } if id
      end

      if type.blank? || type == "Team"
        id = extract_id(path, resource: "teams")
        return { type: "Team", id: id } if id
      end

      if type.blank? || type == "Organization"
        id = extract_id(path, resource: "organizations")
        return { type: "Organization", id: id } if id
      end

      nil
    end

    def extract_id(path_or_url, resource:)
      path = path_or_url.to_s
      path = URI.parse(path).path if path.match?(%r{\Ahttps?://}i)
      # Supports numeric ids and friendly to_param slugs ("12-software-engineer").
      match = path.match(%r{/#{Regexp.escape(resource)}/(\d+)(?:-|/|\z|\?)})
      match && match[1].to_i
    rescue URI::InvalidURIError
      nil
    end

    def helpers
      Rails.application.routes.url_helpers
    end
  end
end
