# frozen_string_literal: true

module LinkedWork
  class SlackConnection
    REQUIRED_LIST_SCOPES = %w[lists:read files:read].freeze

    def initialize(teammate)
      @teammate = teammate
      @identity = teammate&.slack_search_identity
    end

    def token
      @identity&.raw_credentials&.dig("token")
    end

    def scopes
      @identity&.raw_credentials&.dig("scope").to_s.split(/[,\s]+/).reject(&:blank?)
    end

    def connected?
      token.present?
    end

    def lists_ready?
      connected? && REQUIRED_LIST_SCOPES.all? { |scope| scopes.include?(scope) }
    end

    def needs_reconnect?
      connected? && !lists_ready?
    end

    def team_id
      @identity&.raw_credentials&.dig("team_id")
    end
  end
end
