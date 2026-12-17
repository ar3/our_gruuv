# frozen_string_literal: true

module AgentTools
  # Read-only award destinations for a question or names. Reuses the Ask OG pack.
  class ListMilestoneAwardDestinations < Base
    def call(context:, query: nil, **_ignored)
      context.authorize!(context.organization, :show?)

      q = query.to_s.strip
      return err("query is required", code: "validation_failed") if q.blank?

      ok(Assistant::MilestoneAwardDestinations.call(context: context, query: q))
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    end
  end
end
