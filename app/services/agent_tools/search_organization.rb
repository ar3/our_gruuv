# frozen_string_literal: true

module AgentTools
  # Org search via GlobalSearchQuery; same surface as Organizations::SearchController.
  class SearchOrganization < Base
    def call(context:, query:, detail: Detail::DEFAULT, impersonating_teammate: nil, **_ignored)
      context.authorize!(context.organization, :view_search?)
      detail_level = Detail.normalize(detail)

      q = query.to_s.strip
      return err("query is required", code: "validation_failed") if q.blank?

      results = GlobalSearchQuery.new(
        query: q,
        current_organization: context.organization,
        current_teammate: context.company_teammate,
        impersonating_teammate: impersonating_teammate
      ).call

      assignments = Array(results[:assignments]).reject(&:archived?).first(10)
      if Detail.expensive?(detail_level)
        ActiveRecord::Associations::Preloader.new(
          records: assignments,
          associations: :assignment_outcomes
        ).call
      end

      abilities = Array(results[:abilities]).reject(&:archived?).first(10)

      ok(
        query: q,
        detail: detail_level,
        total_count: results[:total_count],
        people: summarize_people(context, results[:people]),
        go_to: Array(results[:go_to]).first(10).map { |e| { label: e.label, path: e.path, section: e.section_label } },
        teams: Array(results[:teams]).first(10).map { |team|
          {
            name: team.name,
            team_type: team.team_type,
            path: RecordPaths.team_path(context, team),
            department: MaapSerializers.department_ref(context, team.department)
          }
        },
        departments: Array(results[:departments]).first(10).map { |department|
          {
            name: department.display_name,
            path: RecordPaths.department_path(context, department)
          }
        },
        assignments: assignments.map { |a|
          MaapSerializers.assignment(context, a, detail: detail_level)
        },
        abilities: abilities.map { |a|
          MaapSerializers.ability(context, a, detail: detail_level)
        },
        titles: Array(results[:titles]).first(10).map { |t|
          clarity, reason = MaapSerializers.title_path_clarity(t)
          MaapSerializers.title_summary(context, t).merge(
            end_cap: t.end_cap?,
            path_clarity: clarity,
            path_clarity_reason: reason
          )
        },
        positions: Array(results[:positions]).reject(&:archived?).first(10).map { |position|
          MaapSerializers.position(context, position, detail: "minimal")
        },
        values: Array(results[:aspirations]).first(10).map { |aspiration|
          {
            name: aspiration.name,
            description: aspiration.description.to_s.truncate(200).presence,
            path: RecordPaths.aspiration_path(context, aspiration)
          }
        },
        observations: Array(results[:observations]).first(10).map { |o|
          { story_preview: o.story.to_s.truncate(120), path: RecordPaths.observation_path(context, o) }
        },
        clarity_documents: Array(results[:documents]).first(10).map { |document|
          ClaritySerializers.search_row(context, document)
        },
        goals: Array(results[:goals]).first(10).map { |goal|
          {
            title: goal.title,
            owner: goal.search_owner_name,
            status: goal.search_status_label,
            path: RecordPaths.goal_path(context, goal)
          }
        },
        seats: Array(results[:seats]).first(10).map { |seat|
          {
            name: seat.display_name,
            state: seat.state_display_label,
            path: RecordPaths.seat_path(context, seat)
          }
        },
        clarity_albums: Array(results[:albums]).first(10).map { |album|
          {
            name: album.name,
            path: RecordPaths.clarity_album_path(context, album)
          }
        }
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ArgumentError => e
      err(e.message, code: "validation_failed")
    end

    private

    def summarize_people(context, people)
      Array(people).first(10).filter_map do |person|
        teammate = person.teammates.find_by(organization: context.organization)
        next if teammate.nil?

        {
          name: person.display_name,
          email: person.email,
          path: RecordPaths.teammate_path(context, teammate)
        }
      end
    end
  end
end
