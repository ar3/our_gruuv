# frozen_string_literal: true

module Teams
  # Shared create-from-picker flow for typed teams (Library co-owners, MAAP Maintainers, etc.).
  class CreateTypedTeam
    Result = Struct.new(:team, :errors, keyword_init: true)

    def initialize(organization:, name:, member_ids:, actor:, team_type:)
      @organization = organization
      @name = name.to_s.strip
      @member_ids = Array(member_ids).map(&:to_i).reject(&:zero?).uniq
      @actor = actor
      @team_type = team_type.to_s
    end

    def call
      unless Team::TEAM_TYPES.include?(@team_type)
        return Result.new(team: nil, errors: [ "Invalid team type" ])
      end

      if @name.blank?
        return Result.new(team: nil, errors: [ "Name can't be blank" ])
      end

      allowable_ids = CompanyTeammate.employed.where(organization: @organization).pluck(:id).to_set
      member_ids = @member_ids.select { |id| allowable_ids.include?(id) }
      member_ids << @actor.id if @actor && allowable_ids.include?(@actor.id)
      member_ids.uniq!

      team = nil
      Team.transaction do
        team = Team.create!(
          company: @organization,
          name: @name,
          team_type: @team_type
        )
        member_ids.each do |teammate_id|
          team.team_members.create!(company_teammate_id: teammate_id)
        end
      end

      Result.new(team: team, errors: [])
    rescue ActiveRecord::RecordInvalid => e
      Result.new(team: nil, errors: e.record.errors.full_messages)
    end
  end
end
