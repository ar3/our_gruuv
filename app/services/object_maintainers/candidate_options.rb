# frozen_string_literal: true

module ObjectMaintainers
  class CandidateOptions
    CREATE_MAAP_MAINTAINERS_KEY = "__create_maap_maintainers_team__".freeze

    def self.call(organization:)
      new(organization: organization).call
    end

    def initialize(organization:)
      @organization = organization
    end

    def call
      grouped = []

      department_options = @organization.departments.active
        .sort_by { |department| department.display_name.to_s.downcase }
        .map do |department|
          [ department.display_name, "Department_#{department.id}" ]
        end
      grouped << [ "Departments", department_options ] if department_options.any?

      teams = @organization.teams.active.includes(:department).to_a
      grouped.concat(team_optgroups(teams))

      teammate_options = CompanyTeammate.employed
        .where(organization: @organization)
        .includes(:person)
        .joins(:person)
        .order("people.last_name ASC", "people.first_name ASC")
        .map do |teammate|
          name = teammate.person.display_name
          [ name, "CompanyTeammate_#{teammate.id}" ]
        end
      grouped << [ "People", teammate_options ] if teammate_options.any?

      grouped
    end

    private

    def team_optgroups(teams)
      by_type = teams.group_by(&:team_type)
      Team::TEAM_TYPES.filter_map do |type|
        type_teams = Array(by_type[type])
        next if type_teams.empty?

        label = Team::TEAM_TYPE_LABELS[type] || type.humanize
        options = type_teams
          .map { |team| [ team.display_name_with_department, "Team_#{team.id}" ] }
          .sort_by { |display, _key| display.to_s.downcase }
        [ "Teams · #{label}", options ]
      end
    end
  end
end
