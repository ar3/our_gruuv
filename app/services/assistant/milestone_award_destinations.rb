# frozen_string_literal: true

module Assistant
  # Packs teammate-scoped milestone award destinations mentioned in an Ask OG question.
  # Ask OG must not invent Grow by Abilities, calibration, or teammate+ability paths.
  class MilestoneAwardDestinations
    MAX_TEAMMATES = 8
    MAX_ABILITIES = 8
    MAX_ABILITY_PAGES = 16

    RANKING_NOTE = [
      "Awarding a milestone: if the employee is unnamed, explain the ranking and ask who.",
      "If the named employee has no earned milestones yet, send them to calibration first.",
      "If the employee and ability are both named, link the teammate + ability page first, then Grow by Abilities.",
      "If only the employee is named, link Grow by Abilities.",
      "Mention Bulk award milestones last, as a manager override.",
      "If can_award_milestone is false, still explain the path and say the asker cannot award that person."
    ].join(" ").freeze

    def self.call(context:, query:)
      new(context: context, query: query).call
    end

    def initialize(context:, query:)
      @context = context
      @query = query.to_s
      @award_context = AgentTools::TeammateAwardContext.new(context)
    end

    def call
      teammates = mentioned_teammates
      abilities = mentioned_abilities
      {
        ranking: RANKING_NOTE,
        destinations: teammates.map { |teammate| destination_for(teammate, abilities) }
      }
    end

    private

    def destination_for(teammate, abilities)
      row = @award_context.serialize(teammate)
      row[:abilities] = ability_pages_for(teammate, abilities)
      row
    end

    def ability_pages_for(teammate, abilities)
      return [] unless @award_context.can_view_teammate_ability?(teammate)

      abilities.first(MAX_ABILITIES).map { |ability| @award_context.teammate_ability_row(teammate, ability) }
        .first(MAX_ABILITY_PAGES)
    end

    def mentioned_teammates
      visible_teammates.select { |teammate| mentioned_teammate?(teammate) }.first(MAX_TEAMMATES)
    end

    def mentioned_abilities
      visible_abilities.select { |ability| mentioned_label?(ability.name) }.first(MAX_ABILITIES)
    end

    def visible_teammates
      relation = CompanyTeammatesQuery.new(
        @context.organization,
        {},
        current_person: @context.person
      ).call.includes(:person, :ability_milestone_calibration)

      teammates, = AgentTools::ListPagination.scan_relation(relation)
      teammates.select { |teammate| Pundit.policy(@context.pundit_user, teammate).show? }
    end

    def visible_abilities
      company = @context.organization.root_company || @context.organization
      relation = @context.policy_scope(Ability).unarchived.where(company_id: company.id)
      abilities, = AgentTools::ListPagination.scan_relation(relation)
      abilities.select { |ability| Pundit.policy(@context.pundit_user, ability).show? }
    end

    def mentioned_teammate?(teammate)
      person = teammate.person
      return false if person.blank?

      mentioned_label?(person.display_name) ||
        mentioned_label?(person.casual_name) ||
        mentioned_name_part?(person.preferred_name) ||
        mentioned_name_part?(person.first_name) ||
        mentioned_name_part?(person.last_name)
    end

    def mentioned_label?(label)
      needle = label.to_s.strip.downcase
      return false if needle.length < 2

      query_text.include?(needle)
    end

    def mentioned_name_part?(part)
      token = part.to_s.strip.downcase
      return false if token.length < 3

      query_tokens.include?(token)
    end

    def query_text
      @query_text ||= @query.downcase
    end

    def query_tokens
      @query_tokens ||= query_text.scan(/[a-z0-9']+/)
    end
  end
end
