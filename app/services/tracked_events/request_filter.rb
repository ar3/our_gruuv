# frozen_string_literal: true

module TrackedEvents
  # Decides whether an anonymous request looks like a person (not a crawler, link unfurler, or prefetch).
  module RequestFilter
    BOT_USER_AGENT_PATTERN = /
      bot|crawl|spider|slurp|facebookexternalhit|linkedinbot|slackbot|
      twitterbot|whatsapp|preview|headless|curl|wget|python|go-http-client|
      uptime|pingdom|datadog|newrelic|sentry|ahrefs|semrush|mj12bot|bytespider
    /ix

    module_function

    def human_request?(request)
      return false unless request&.get?
      return false if prefetch?(request)

      !bot_user_agent?(request.user_agent)
    end

    def prefetch?(request)
      purpose = request.headers["Purpose"] || request.headers["Sec-Purpose"] || request.headers["X-Moz"]
      purpose.to_s.downcase.include?("prefetch")
    end

    def bot_user_agent?(user_agent)
      user_agent.blank? || BOT_USER_AGENT_PATTERN.match?(user_agent)
    end
  end
end
