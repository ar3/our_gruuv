# frozen_string_literal: true

module Teams
  # Sets this team as the single maintainer for selected Assignment / Position / Ability ids.
  # Objects previously maintained by this team but not selected are cleared (if unrestricted)
  # or left alone when the actor cannot abandon coverage.
  class SetMaintainedObjects
    def initialize(team:, actor:, assignment_ids:, position_ids:, ability_ids:, unrestricted:)
      @team = team
      @actor = actor
      @assignment_ids = Array(assignment_ids).map(&:to_i).reject(&:zero?).uniq
      @position_ids = Array(position_ids).map(&:to_i).reject(&:zero?).uniq
      @ability_ids = Array(ability_ids).map(&:to_i).reject(&:zero?).uniq
      @unrestricted = unrestricted
    end

    def call
      organization = @team.company

      desired = []
      desired.concat(organization.assignments.where(id: @assignment_ids).to_a)
      desired.concat(
        Position.joins(:title).where(titles: { company_id: organization.id }, id: @position_ids).to_a
      )
      desired.concat(organization.abilities.where(id: @ability_ids).to_a)

      desired_keys = desired.map { |record| [ record.class.name, record.id ] }.to_set
      current_memberships = @team.object_maintainerships.includes(:maintainable).to_a

      ObjectMaintainer.transaction do
        current_memberships.each do |membership|
          key = [ membership.maintainable_type, membership.maintainable_id ]
          next if desired_keys.include?(key)

          # Removing this team as maintainer
          if @unrestricted || !membership.includes_teammate?(@actor)
            membership.destroy!
          end
        end

        desired.each do |record|
          existing = record.object_maintainer
          if existing&.maintainer == @team
            next
          end

          if existing && !@unrestricted && existing.includes_teammate?(@actor) &&
             !ObjectMaintainer.new(maintainer: @team).includes_teammate?(@actor)
            next
          end

          if existing
            existing.update!(maintainer: @team, added_by: @actor)
          else
            record.create_object_maintainer!(maintainer: @team, added_by: @actor)
          end
        end
      end

      true
    end
  end
end
