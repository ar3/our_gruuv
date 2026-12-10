# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthNudges::SignalContextBuilder do
  it "includes Clarity waiting-state counts for Check-ins Health" do
    company = create(:organization, :company)
    teammate = create(:company_teammate, organization: company)
    EngagementHealthStatus.create!(
      teammate: teammate,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Assignment",
      entity_id: 9,
      status: EngagementHealth::WARNING,
      inputs: {
        "name" => "Support Desk",
        "needs_attention_at" => (Date.current + 5.days).iso8601,
        "open_employee_completed" => false,
        "open_manager_completed" => true
      },
      computed_at: Time.current
    )

    payload = described_class.call(
      organization: company,
      health_object: "check_ins_health",
      people: [
        {
          teammate: teammate,
          teammate_id: teammate.id,
          name: "Alex",
          worst_status: EngagementHealth::WARNING,
          attention_items: [
            {
              category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
              status: EngagementHealth::WARNING,
              short_title: "Clarity Check-ins"
            }
          ]
        }
      ]
    )

    dated = payload[:people].sole[:dated_signals].sole
    expect(dated[:clarity_workflow][:waiting_on_employee_count]).to eq(1)
    expect(dated[:clarity_workflow][:waiting_on_employee_names]).to eq(["Support Desk"])
  end
end
