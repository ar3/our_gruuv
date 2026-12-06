# frozen_string_literal: true

module LinkedWork
  class JiraConnection
    REQUIRED_SCOPES = %w[read:jira-work].freeze

    def initialize(teammate)
      @teammate = teammate
      @identity = teammate&.jira_identity
    end

    def identity
      @identity
    end

    def token
      credentials["token"]
    end

    def refresh_token
      credentials["refresh_token"]
    end

    def scopes
      credentials["scope"].to_s.split(/[,\s]+/).reject(&:blank?)
    end

    def connected?
      token.present?
    end

    def work_ready?
      connected? && REQUIRED_SCOPES.all? { |scope| scopes.include?(scope) }
    end

    def needs_reconnect?
      @identity.present? && !work_ready?
    end

    def sites
      Array(credentials["sites"])
    end

    def cloud_id
      credentials["cloud_id"].presence || sites.first&.dig("id")
    end

    def site_url
      site = sites.find { |row| row["id"].to_s == cloud_id.to_s }
      (site&.dig("url") || credentials["site_url"]).to_s.chomp("/")
    end

    def site_for_host(host)
      hostname = host.to_s.downcase
      sites.find { |row| URI.parse(row["url"].to_s).host.to_s.downcase == hostname }
    rescue URI::InvalidURIError
      nil
    end

    def select_site!(cloud_id)
      site = sites.find { |row| row["id"].to_s == cloud_id.to_s }
      return false unless site && @identity

      data = (@identity.raw_data || {}).deep_dup
      data["credentials"] ||= {}
      data["credentials"]["cloud_id"] = site["id"]
      data["credentials"]["site_url"] = site["url"]
      data["credentials"]["site_name"] = site["name"]
      @identity.update!(raw_data: data)
      @identity.reload
      true
    end

    def credentials
      @identity&.raw_credentials || {}
    end
  end
end
