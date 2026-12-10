# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthNudges::ProtectFlowNudgeContextBuilder do
  it "exposes One Thing priority order aligned with the carousel builder" do
    expect(described_class::ONE_THING_PRIORITY_ORDER.size).to eq(OneOnOne::PriorityCarouselBuilder::PRIORITY_TOTAL)
    expect(described_class::ONE_THING_PRIORITY_ORDER.map { |row| row[:position] }).to eq((1..13).to_a)
  end

  it "puts Milestones last in signal_priority_order" do
    expect(described_class::SIGNAL_PRIORITY_ORDER).to eq([
      EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      EngagementHealth::CATEGORY_GOAL_CONFIDENCE,
      EngagementHealth::CATEGORY_OGO_GIVEN,
      EngagementHealth::CATEGORY_OGO_RECEIVED,
      EngagementHealth::CATEGORY_MILESTONES
    ])
  end

  it "includes dated_signals with clear_by_date for unhealthy clarity items" do
    company = create(:organization, :company)
    teammate = create(:company_teammate, organization: company)
    create(:one_on_one_link, teammate: teammate, url: "https://example.com")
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
        "open_employee_completed" => true,
        "open_manager_completed" => false
      },
      computed_at: Time.current
    )

    payload = described_class.call(
      organization: company,
      people: [
        {
          teammate: teammate,
          teammate_id: teammate.id,
          name: "Alex",
          worst_status: EngagementHealth::WARNING,
          steady_count: 4,
          week_needs_work_count: 1,
          statuses: [],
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

    expect(payload[:signal_priority_order]).to be_present
    expect(payload[:people].sole).to have_key(:one_thing_needing_attention)
    dated = payload[:people].sole[:dated_signals].sole
    expect(dated[:category]).to eq(EngagementHealth::CATEGORY_REQUIRED_CLARITY)
    expect(dated[:focus][:name]).to eq("Support Desk")
    expect(dated[:clear_by_date]).to be_present
    expect(dated[:other_unhealthy_count]).to eq(0)
    expect(dated[:clarity_workflow][:waiting_on_manager_count]).to eq(1)
    expect(dated[:clarity_workflow][:waiting_on_manager_names]).to eq(["Support Desk"])
    expect(dated[:clarity_workflow][:three_step]).to include("3-step")
  end
end
