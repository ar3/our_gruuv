# frozen_string_literal: true

# Neighborhood series for company Admin pages (settings, data movement, billing).
# Header switcher matches Inboxes / Huddles / Insights.
module AdminSeriesHeaderHelper
  SERIES_LABEL = "Admin"

  def admin_series_open?(organization = current_organization)
    admin_series_members(organization).size > 1
  end

  def admin_series_members(organization)
    company = organization.root_company || organization
    members = [
      { key: :directory, label: "Directory", path: organization_admin_directory_path(organization), icon: "bi-gear" }
    ]
    members << { key: :company_preferences, label: "#{company.name} Preferences", path: edit_organization_company_preference_path(organization), icon: "bi-sliders" } if policy(company).view_company_preferences?
    members << { key: :prompt_templates, label: "#{company_label_plural('prompt', 'Prompt')} Templates", path: organization_prompt_templates_path(organization), icon: "bi-file-text" } if policy(company).view_prompt_templates?
    members << { key: :slack, label: "Slack Settings", path: organization_slack_path(organization), icon: "bi-slack" } if policy(organization).view_slack_settings?
    members << { key: :integrations, label: "Integrations", path: organization_integrations_path(organization), icon: "bi-plug" } if policy(organization).show?
    members << { key: :bulk_sync_events, label: "Bulk Events", path: organization_bulk_sync_events_path(organization), icon: "bi-arrow-repeat" } if policy(company).view_bulk_sync_events?
    members << { key: :bulk_downloads, label: "Bulk Downloads", path: organization_bulk_downloads_path(organization), icon: "bi-download" } if policy(company).view_bulk_sync_events?
    members << { key: :value, label: "Value", path: organization_value_path(organization), icon: "bi-graph-up-arrow" } if policy(organization).show?
    members << { key: :billing, label: "Billing", path: organization_billing_path(organization), icon: "bi-receipt" } if policy(organization).view_billing?
    members
  end

  def admin_series_member_blurb(key)
    {
      company_preferences: "Terminology, labels, and company-wide behavior.",
      prompt_templates: "Reflection prompt templates teammates answer.",
      slack: "Slack workspace connection, channels, and refresh settings.",
      integrations: "MCP and API access for automating OurGruuv.",
      bulk_sync_events: "Uploads and syncs that change many records at once.",
      bulk_downloads: "CSV exports of teammates, MAAP, and more.",
      value: "Transparent value OurGruuv delivered in a timeframe.",
      billing: "Value-based billing and invoices."
    }.fetch(key.to_sym, "Open this admin page.")
  end

  def admin_series_page?
    admin_series_current_key_for_controller.present?
  end

  def admin_nav_active?
    admin_series_page?
  end

  def admin_series_current_key
    admin_series_current_key_for_controller || :directory
  end

  def admin_series_current_label(organization = current_organization)
    key = admin_series_current_key
    admin_series_members(organization).find { |member| member[:key] == key }&.fetch(:label) || SERIES_LABEL
  end

  def admin_series_menu_items(organization, current_key: admin_series_current_key)
    admin_series_members(organization).map do |member|
      member.merge(current: member[:key] == current_key)
    end
  end

  private

  def admin_series_current_key_for_controller
    case controller_path.to_s
    when "organizations/admin_directory" then :directory
    when "organizations/company_preferences" then :company_preferences
    when "organizations/prompt_templates" then (action_name.to_s == "index" ? :prompt_templates : nil)
    when "organizations/slack" then (action_name.to_s == "show" ? :slack : nil)
    when "organizations/integrations" then :integrations
    when "bulk_sync_events" then (action_name.to_s == "index" ? :bulk_sync_events : nil)
    when "organizations/bulk_downloads" then (action_name.to_s == "index" ? :bulk_downloads : nil)
    when "organizations/value_billing" then :value
    when "organizations/billing" then (action_name.to_s == "show" ? :billing : nil)
    end
  end
end
