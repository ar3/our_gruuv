# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthNudges::ClarityWaitingState do
  def item(status:, inputs:)
    EngagementHealthStatus.new(
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      status: status,
      inputs: inputs
    )
  end

  it "counts waiting buckets for Needs Attention and Warning items only" do
    state = described_class.for_items(
      [
        item(status: EngagementHealth::NEEDS_ATTENTION, inputs: {
          "name" => "Support Desk",
          "open_employee_completed" => true,
          "open_manager_completed" => false
        }),
        item(status: EngagementHealth::WARNING, inputs: {
          "name" => "Onboarding",
          "open_employee_completed" => false,
          "open_manager_completed" => true
        }),
        item(status: EngagementHealth::WARNING, inputs: {
          "name" => "Position",
          "open_employee_completed" => true,
          "open_manager_completed" => true
        }),
        item(status: EngagementHealth::NEEDS_ATTENTION, inputs: {
          "name" => "Values",
          "open_employee_completed" => false,
          "open_manager_completed" => false
        }),
        item(status: EngagementHealth::HEALTHY, inputs: {
          "name" => "Healthy Early",
          "open_employee_completed" => true,
          "open_manager_completed" => false
        })
      ]
    )

    expect(state[:waiting_on_manager_count]).to eq(1)
    expect(state[:waiting_on_manager_names]).to eq(["Support Desk"])
    expect(state[:waiting_on_employee_count]).to eq(1)
    expect(state[:waiting_on_employee_names]).to eq(["Onboarding"])
    expect(state[:ready_to_review_together_count]).to eq(1)
    expect(state[:ready_to_review_together_names]).to eq(["Position"])
    expect(state[:neither_side_done_count]).to eq(1)
  end

  it "builds a counts-only suggested clause and omits zero buckets" do
    clause = described_class.suggested_clause(
      {
        waiting_on_manager_count: 3,
        waiting_on_employee_count: 1,
        ready_to_review_together_count: 2
      },
      employee_name: "Alex"
    )

    expect(clause).to eq("3 waiting on you, 1 waiting on Alex, 2 ready to review together")
    expect(described_class.suggested_clause({ waiting_on_manager_count: 0 }, employee_name: "Alex")).to be_nil
  end
end
