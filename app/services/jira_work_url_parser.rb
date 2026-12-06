# frozen_string_literal: true

class JiraWorkUrlParser
  Result = Struct.new(:object_type, :external_id, :host, :site_url, keyword_init: true)
  ISSUE_KEY = /([A-Z][A-Z0-9]+-\d+)/i
  PROJECT_KEY = /([A-Z][A-Z0-9]+)/i

  def self.parse(url)
    new(url).parse
  end

  def initialize(url)
    @url = url.to_s.strip
  end

  def parse
    uri = URI.parse(@url)
    return nil if uri.host.blank?
    return nil unless jira_host?(uri)

    host = uri.host
    site_url = "#{uri.scheme.presence || 'https'}://#{host}"
    issue_key = issue_key_from(uri)
    if issue_key.present?
      return Result.new(object_type: "task", external_id: issue_key.upcase, host: host, site_url: site_url)
    end

    project_key = project_key_from(uri)
    return Result.new(object_type: "project", external_id: project_key.upcase, host: host, site_url: site_url) if project_key.present?

    nil
  rescue URI::InvalidURIError
    nil
  end

  private

  def jira_host?(uri)
    host = uri.host.to_s.downcase
    host.end_with?(".atlassian.net") || @url.include?("/browse/") || @url.include?("/jira/")
  end

  def issue_key_from(uri)
    query = Rack::Utils.parse_query(uri.query)
    selected = query["selectedIssue"].to_s
    return selected if selected.match?(ISSUE_KEY)

    path = uri.path.to_s
    if (match = path.match(%r{/browse/#{ISSUE_KEY}}i))
      return match[1]
    end
    if (match = path.match(%r{/issues/#{ISSUE_KEY}}i))
      return match[1]
    end

    nil
  end

  def project_key_from(uri)
    path = uri.path.to_s
    if (match = path.match(%r{/browse/#{PROJECT_KEY}/?\z}i))
      return match[1] unless match[1].include?("-")
    end
    if (match = path.match(%r{/projects/#{PROJECT_KEY}}i))
      return match[1]
    end

    nil
  end
end
