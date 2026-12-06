# frozen_string_literal: true

class JiraService
  TOKEN_URL = "https://auth.atlassian.com/oauth/token"
  RESOURCES_URL = "https://api.atlassian.com/oauth/token/accessible-resources"

  def initialize(teammate)
    @teammate = teammate
    @connection = LinkedWork::JiraConnection.new(teammate)
  end

  def authenticated?
    @connection.connected?
  end

  def work_ready?
    @connection.work_ready?
  end

  def fetch_accessible_resources
    return failure("Connect Jira to attach Linked Work.") unless authenticated?

    ensure_fresh_token!
    response = HTTP.auth("Bearer #{@connection.token}").get(RESOURCES_URL)
    data = JSON.parse(response.body.to_s)
    unless data.is_a?(Array)
      return failure(data.is_a?(Hash) ? (data["message"] || data["error"] || "Could not load Jira sites.") : "Could not load Jira sites.")
    end

    sites = data.select { |row| Array(row["scopes"]).any? || row["id"].present? }
    { success: true, sites: sites }
  rescue StandardError => e
    failure("Failed to connect to Jira: #{e.message}")
  end

  def fetch_myself(cloud_id: nil)
    jira_get(cloud_id, "/rest/api/3/myself")
  end

  def fetch_issue(issue_id_or_key, cloud_id: nil)
    result = jira_get(
      cloud_id,
      "/rest/api/3/issue/#{CGI.escape(issue_id_or_key.to_s)}",
      fields: "summary,status,assignee,duedate,issuetype,project,parent"
    )
    return result unless result[:success]

    { success: true, issue: result[:data] }
  end

  def fetch_project(project_id_or_key, cloud_id: nil)
    result = jira_get(cloud_id, "/rest/api/3/project/#{CGI.escape(project_id_or_key.to_s)}")
    return result unless result[:success]

    { success: true, project: result[:data] }
  end

  def search_projects(query: nil, cloud_id: nil)
    params = { maxResults: 25, orderBy: "name" }
    params[:query] = query if query.present?
    result = jira_get(cloud_id, "/rest/api/3/project/search", params)
    return result unless result[:success]

    { success: true, projects: Array(result[:data]["values"]) }
  end

  def search_issues(jql:, cloud_id: nil, max_results: 50)
    result = jira_get(
      cloud_id,
      "/rest/api/3/search/jql",
      jql: jql,
      maxResults: max_results,
      fields: "summary,status,assignee,duedate,issuetype,project,parent"
    )
    return result unless result[:success]

    { success: true, issues: Array(result[:data]["issues"]) }
  end

  def refresh_access_token
    identity = @connection.identity
    refresh_token = @connection.refresh_token
    return false if identity.blank? || refresh_token.blank?

    response = HTTP.headers("Content-Type" => "application/json").post(
      TOKEN_URL,
      json: {
        grant_type: "refresh_token",
        client_id: ENV["ATLASSIAN_CLIENT_ID"],
        client_secret: ENV["ATLASSIAN_CLIENT_SECRET"],
        refresh_token: refresh_token
      }
    )
    data = JSON.parse(response.body.to_s)
    return false if data["access_token"].blank?

    raw = (identity.raw_data || {}).deep_dup
    raw["credentials"] ||= {}
    raw["credentials"]["token"] = data["access_token"]
    raw["credentials"]["refresh_token"] = data["refresh_token"] if data["refresh_token"].present?
    raw["credentials"]["expires_at"] = data["expires_in"] ? (Time.current + data["expires_in"].to_i.seconds).iso8601 : nil
    raw["credentials"]["scope"] = data["scope"] if data["scope"].present?
    identity.update!(raw_data: raw)
    @connection = LinkedWork::JiraConnection.new(@teammate.reload)
    true
  rescue StandardError => e
    Rails.logger.error "Jira token refresh error: #{e.message}"
    false
  end

  private

  def jira_get(cloud_id, path, params = {})
    return failure("Connect Jira to attach Linked Work.") unless authenticated?
    return failure("Reconnect Jira to link work.") unless work_ready?

    site_id = cloud_id.presence || @connection.cloud_id
    return failure("Choose a Jira site to load Linked Work.") if site_id.blank?

    ensure_fresh_token!
    response = HTTP.auth("Bearer #{@connection.token}")
                    .headers("Accept" => "application/json")
                    .get("https://api.atlassian.com/ex/jira/#{site_id}#{path}", params: params)
    parse_response(response, path)
  rescue StandardError => e
    failure("Failed to connect to Jira: #{e.message}")
  end

  def ensure_fresh_token!
    expires_at = @connection.credentials["expires_at"]
    return if expires_at.blank?

    expiry = Time.zone.parse(expires_at.to_s)
    refresh_access_token if expiry && expiry <= 2.minutes.from_now
  rescue ArgumentError
    nil
  end

  def parse_response(response, path)
    body = response.body.to_s
    data = body.present? ? JSON.parse(body) : {}
    if response.status.success?
      { success: true, data: data }
    else
      message = data["errorMessages"]&.to_sentence.presence || data["message"] || data["error"] || "Jira #{path} failed"
      message = "Reconnect Jira to link work." if response.status.to_i == 401
      failure(message)
    end
  rescue JSON::ParserError
    failure("Jira #{path} returned an unreadable response.")
  end

  def failure(message)
    { success: false, error: message, message: message }
  end
end
