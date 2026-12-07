# frozen_string_literal: true

module TeamsHealth
  # Backward-compatible spotlight counts for all active teams.
  # Prefer TeamsHealth::Overview for the Health page.
  class Summary
    Result = Overview::Result

    def initialize(organization:, reference_time: Time.current)
      @organization = organization
      @reference_time = reference_time
    end

    def call
      Overview.new(
        organization: @organization,
        team_types: "all",
        reference_time: @reference_time
      ).call
    end
  end
end
