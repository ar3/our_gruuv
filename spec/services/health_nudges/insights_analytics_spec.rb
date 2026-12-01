# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthNudges::InsightsAnalytics do
  it "summarizes sends and consults for the org" do
    company = create(:organization, :company)
    nudger = create(:company_teammate, organization: company)
    manager = create(:company_teammate, organization: company)
    chart_range = 52.weeks.ago..Time.current

    Notification.create!(
      notifiable: manager,
      notification_type: HealthNudges::Service::NOTIFICATION_TYPE,
      status: "sent_successfully",
      message_id: "msg-1",
      metadata: {
        "health_object" => "goals_health",
        "body_source" => HealthNudges::BodySource::SUGGESTED,
        "nudger_company_teammate_id" => nudger.id,
        "manager_company_teammate_id" => manager.id
      }
    )

    OgConsultation.create!(
      kind: OgConsultation::KIND_GOALS_HEALTH_NUDGE,
      subject: manager,
      organization: company,
      triggered_by_teammate: nudger,
      status: "completed",
      billable: true,
      completed_at: Time.current,
      units_total: 1,
      units_completed: 1
    )

    result = described_class.call(organization: company, range: nil, chart_range: chart_range)
    expect(result[:sent_count]).to eq(1)
    expect(result[:consult_count]).to eq(1)
    expect(result[:body_source_pie].first[:name]).to eq("Templated")
    expect(result[:top_nudgers].first[:company_teammate]).to eq(nudger)
    expect(result[:top_managers_nudged].first[:company_teammate]).to eq(manager)
    goals_row = result[:by_health_object].find { |r| r[:health_object] == "goals_health" }
    expect(goals_row[:sent]).to eq(1)
    expect(goals_row[:consults]).to eq(1)
  end
end
