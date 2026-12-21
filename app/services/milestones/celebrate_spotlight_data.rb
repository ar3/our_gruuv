# frozen_string_literal: true

module Milestones
  # Data for the Celebrate Milestones spotlights. Every spotlight starts from milestones the
  # viewer may already see on the page (published, or private ones that pass the policy).
  #
  # - unwindowed: same filters but no timeframe (quarter and Hall of Fame bring their own window)
  # - windowed:   the page's full filter set, timeframe included
  class CelebrateSpotlightData
    HALL_OF_FAME_LEVELS = [4, 5].freeze
    # One award can fill in several levels at once; count it once. Legacy rows have no award.
    AWARD_KEY_SQL = "COALESCE(-teammate_milestones.milestone_award_id, teammate_milestones.id)"
    TOP_PEOPLE_LIMIT = 3
    MOTION_ABILITY_LIMIT = 6

    Awarder = Struct.new(:person, :count, :top_ability, :top_ability_count, keyword_init: true)
    AbilityMotion = Struct.new(:ability, :goal_teammates_count, :awarded_count, keyword_init: true) do
      def activity
        goal_teammates_count + awarded_count
      end
    end

    def initialize(organization:, unwindowed:, windowed:)
      @organization = organization
      @unwindowed = unwindowed
      @windowed = windowed
    end

    def quarter_start
      Date.current.beginning_of_quarter
    end

    def quarter_label
      "Q#{(quarter_start.month - 1) / 3 + 1} #{quarter_start.year}"
    end

    # Highest level per award, newest first.
    def quarter_level_ups
      @quarter_level_ups ||= one_per_award(
        @unwindowed.where(attained_at: quarter_start.beginning_of_day..Time.current)
                   .reorder(attained_at: :desc, milestone_level: :desc)
      )
    end

    def hall_of_fame
      @hall_of_fame ||= one_per_award(
        @unwindowed.where(milestone_level: HALL_OF_FAME_LEVELS)
                   .reorder(milestone_level: :desc, attained_at: :desc)
      )
    end

    # Abilities with the most teammates working on open goals for them, plus milestones awarded.
    def abilities_in_motion
      @abilities_in_motion ||= begin
        awarded = @windowed.reorder(nil).group("teammate_milestones.ability_id").distinct.count(Arel.sql(AWARD_KEY_SQL))
        goal_teammates = open_goal_teammate_counts_by_ability
        ability_ids = (awarded.keys + goal_teammates.keys).uniq
        abilities = Ability.where(id: ability_ids, company_id: @organization.id).index_by(&:id)

        ability_ids.filter_map do |id|
          next unless abilities[id]

          AbilityMotion.new(ability: abilities[id], goal_teammates_count: goal_teammates.fetch(id, 0), awarded_count: awarded.fetch(id, 0))
        end.sort_by { |row| [-row.activity, row.ability.name.downcase] }.first(MOTION_ABILITY_LIMIT)
      end
    end

    def top_awarders
      @top_awarders ||= top_people(@windowed, "teammate_milestones.certifying_teammate_id")
    end

    def top_cosigners
      @top_cosigners ||= top_people(
        @windowed.where.not(milestone_awards: { cosigning_teammate_id: nil })
                 .where.not(milestone_awards: { cosigner_signed_at: nil }),
        "milestone_awards.cosigning_teammate_id"
      )
    end

    private

    def one_per_award(scope)
      scope.to_a.uniq { |milestone| milestone.milestone_award_id ? "award-#{milestone.milestone_award_id}" : "milestone-#{milestone.id}" }
    end

    def open_goal_teammate_counts_by_ability
      teammate_ids = CompanyTeammate.where(organization: @organization, last_terminated_at: nil).select(:id)
      GoalAssociation
        .joins(:goal)
        .where(associable_type: "Ability")
        .where(associable_id: Ability.where(company_id: @organization.id).select(:id))
        .where(goals: { owner_type: "CompanyTeammate", owner_id: teammate_ids })
        .merge(Goal.incomplete_unarchived)
        .group("goal_associations.associable_id")
        .distinct
        .count("goals.owner_id")
    end

    def top_people(scope, teammate_column)
      rows = scope.reorder(nil).group(teammate_column, "teammate_milestones.ability_id").distinct.count(Arel.sql(AWARD_KEY_SQL))
      return [] if rows.empty?

      by_teammate = Hash.new { |hash, key| hash[key] = {} }
      rows.each { |(teammate_id, ability_id), count| by_teammate[teammate_id][ability_id] = count }

      ranked = by_teammate.map { |teammate_id, counts| [teammate_id, counts.values.sum, counts] }
                          .sort_by { |teammate_id, total, _| [-total, teammate_id] }
                          .first(TOP_PEOPLE_LIMIT)

      teammates = CompanyTeammate.includes(:person).where(id: ranked.map(&:first)).index_by(&:id)
      abilities = Ability.where(id: ranked.flat_map { |_, _, counts| counts.keys }).index_by(&:id)

      ranked.filter_map do |teammate_id, total, counts|
        teammate = teammates[teammate_id]
        next unless teammate

        top_ability_id, top_count = counts.max_by { |ability_id, count| [count, -ability_id] }
        Awarder.new(person: teammate.person, count: total, top_ability: abilities[top_ability_id], top_ability_count: top_count)
      end
    end
  end
end
