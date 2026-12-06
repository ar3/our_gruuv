# frozen_string_literal: true

class Organizations::CompanyTeammates::Jira::OauthController < ApplicationController
  include Organizations::ResolvesMeTeammateParam

  before_action :require_authentication
  before_action :set_organization, except: [:callback]
  before_action :set_organization_and_teammate_from_state, only: [:callback]
  before_action :set_teammate, only: [:authorize, :disconnect]
  before_action :ensure_own_teammate!, only: [:authorize, :disconnect]

  PROVIDER = "jira"
  DEFAULT_SCOPE = "read:jira-work read:jira-user write:jira-work offline_access"

  def authorize
    client_id = ENV["ATLASSIAN_CLIENT_ID"]
    redirect_uri = jira_oauth_callback_url
    scope = ENV.fetch("ATLASSIAN_OAUTH_SCOPE", DEFAULT_SCOPE)
    source = params[:source].presence || "identities"
    return_url = params[:return_to] || params[:return_url]
    return_url_encoded = return_url.present? ? Base64.urlsafe_encode64(return_url) : ""
    state = "#{@organization.id}_#{@teammate.id}_#{source}_#{return_url_encoded}"

    oauth_url =
      "https://auth.atlassian.com/authorize?" \
      "audience=api.atlassian.com" \
      "&client_id=#{CGI.escape(client_id.to_s)}" \
      "&scope=#{CGI.escape(scope)}" \
      "&redirect_uri=#{CGI.escape(redirect_uri)}" \
      "&state=#{CGI.escape(state)}" \
      "&response_type=code" \
      "&prompt=consent"

    redirect_to oauth_url, allow_other_host: true
  end

  def callback
    code = params[:code]
    if code.blank?
      redirect_to oauth_fallback_path, alert: "Jira connection was cancelled or failed."
      return
    end

    response = HTTP.headers("Content-Type" => "application/json").post(
      "https://auth.atlassian.com/oauth/token",
      json: {
        grant_type: "authorization_code",
        client_id: ENV["ATLASSIAN_CLIENT_ID"],
        client_secret: ENV["ATLASSIAN_CLIENT_SECRET"],
        code: code,
        redirect_uri: jira_oauth_callback_url
      }
    )
    data = JSON.parse(response.body.to_s)
    access_token = data["access_token"]
    if access_token.blank?
      redirect_to oauth_fallback_path, alert: "Failed to connect Jira: #{data['error_description'] || data['error'] || 'Unknown error'}"
      return
    end

    resources = JSON.parse(HTTP.auth("Bearer #{access_token}").get("https://api.atlassian.com/oauth/token/accessible-resources").body.to_s)
    sites = Array(resources).select { |row| row["id"].present? }
    if sites.empty?
      redirect_to oauth_fallback_path, alert: "Failed to connect Jira: no Jira site was granted."
      return
    end

    site = sites.first
    myself = JSON.parse(
      HTTP.auth("Bearer #{access_token}")
          .headers("Accept" => "application/json")
          .get("https://api.atlassian.com/ex/jira/#{site['id']}/rest/api/3/myself")
          .body.to_s
    )
    account_id = myself["accountId"]
    if account_id.blank?
      redirect_to oauth_fallback_path, alert: "Failed to get user information from Jira."
      return
    end

    identity = @teammate.teammate_identities.find_or_initialize_by(provider: PROVIDER)
    identity.uid = account_id
    identity.email = myself["emailAddress"]
    identity.name = myself["displayName"]
    identity.profile_image_url = myself.dig("avatarUrls", "48x48")
    identity.raw_data = {
      "info" => myself,
      "credentials" => {
        "token" => access_token,
        "refresh_token" => data["refresh_token"],
        "expires_at" => data["expires_in"] ? (Time.current + data["expires_in"].to_i.seconds).iso8601 : nil,
        "scope" => data["scope"],
        "cloud_id" => site["id"],
        "site_url" => site["url"],
        "site_name" => site["name"],
        "sites" => sites.map { |row| { "id" => row["id"], "url" => row["url"], "name" => row["name"] } }
      },
      "extra" => data
    }

    if identity.save
      redirect_to oauth_fallback_path, notice: "Jira account connected successfully."
    else
      redirect_to oauth_fallback_path, alert: "Failed to save Jira identity: #{identity.errors.full_messages.join(', ')}"
    end
  rescue StandardError => e
    Rails.logger.error "Jira OAuth error: #{e.message}"
    Rails.logger.error e.backtrace.first(10).join("\n")
    redirect_to oauth_fallback_path, alert: "Failed to connect Jira: #{e.message}"
  end

  def disconnect
    identity = @teammate.jira_identity
    if identity&.destroy
      redirect_to disconnect_fallback_path, notice: "Jira account disconnected successfully."
    elsif identity.nil?
      redirect_to disconnect_fallback_path, alert: "No Jira account connected to disconnect."
    else
      redirect_to disconnect_fallback_path, alert: "Failed to disconnect Jira. Please try again."
    end
  end

  private

  def organization
    @organization
  end

  def set_organization
    @organization = Organization.find(params[:organization_id])
  end

  def set_teammate
    @teammate = find_organization_teammate!(params[:company_teammate_id])
  end

  def set_organization_and_teammate_from_state
    state = params[:state]
    if state.blank?
      redirect_to root_path, alert: "Invalid OAuth callback: missing state parameter"
      return
    end

    parts = state.split("_", 4)
    @organization = Organization.find(parts[0])
    @teammate = CompanyTeammate.find(parts[1])
    @oauth_source = parts[2].presence || "identities"
    @return_url = parts[3].present? ? Base64.urlsafe_decode64(parts[3]) : nil
  rescue ActiveRecord::RecordNotFound, ArgumentError
    redirect_to root_path, alert: "Invalid OAuth callback: organization or teammate not found"
  end

  def ensure_own_teammate!
    return if @teammate.person_id == current_person.id

    redirect_to organization_company_teammate_path(@organization, @teammate),
                alert: "You can only connect Jira for yourself."
  end

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to connect Jira.", flash_key: :alert)
  end

  def oauth_fallback_path
    return @return_url if @return_url.present?

    organization_company_teammate_path(@organization, @teammate)
  end

  def disconnect_fallback_path
    return_to = params[:return_to].presence
    return return_to if return_to.present?

    organization_company_teammate_path(@organization, @teammate)
  end
end
