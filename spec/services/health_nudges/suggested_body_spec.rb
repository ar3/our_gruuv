# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthNudges::SuggestedBody do
  let(:company) { create(:organization, :company) }
  let(:manager) { create(:company_teammate, organization: company) }

  it "includes greeting, summary, closing, and per-employee focus lines under the Slack budget" do
    message = HealthNudges::Message.new(
      health_object: "protect_flow",
      organization: company,
      manager_teammate: manager,
      spotlight_stats: {
        total_employees: 1,
        healthy_count: 0,
        needs_attention_count: 1,
        current_steady_signals: 4,
        improved_signal_count: 0,
        total_signal_count: 5
      }
    )
    people = [
      {
        name: "Alex",
        worst_status: EngagementHealth::NEEDS_ATTENTION,
        attention_items: [
          {
            short_title: "Clarity Check-ins",
            status_label: "Needs Attention",
            category: EngagementHealth::CATEGORY_REQUIRED_CLARITY
          }
        ]
      }
    ]

    body = described_class.call(message: message, people: people)
    expect(body).to include("Hi ")
    expect(body).to include("Alex: focus on Clarity Check-ins (Needs Attention).")
    expect(body.length).to be <= described_class::MAX_CHARS
    expect(body).not_to include("http")
  end

  it "mentions only Clarity when Clarity Check-ins are Needs Attention" do
    message = HealthNudges::Message.new(
      health_object: "protect_flow",
      organization: company,
      manager_teammate: manager,
      spotlight_stats: {
        total_employees: 1,
        healthy_count: 0,
        needs_attention_count: 1,
        current_steady_signals: 3,
        improved_signal_count: 0,
        total_signal_count: 5
      }
    )
    people = [
      {
        name: "Alex",
        worst_status: EngagementHealth::NEEDS_ATTENTION,
        attention_items: [
          {
            short_title: "Clarity Check-ins",
            status: EngagementHealth::NEEDS_ATTENTION,
            status_label: "Needs Attention",
            category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
            opportunity: {
              before: "",
              link_text: "Check in on the Assignment Support Desk",
              after: " — can we get this clear by Dec 14, 2026?"
            }
          },
          {
            short_title: "Goal Confidence",
            status: EngagementHealth::WARNING,
            status_label: "Warning",
            category: EngagementHealth::CATEGORY_GOAL_CONFIDENCE
          }
        ]
      }
    ]

    body = described_class.call(message: message, people: people)
    expect(body).to include("Alex: Check in on the Assignment Support Desk")
    expect(body).to include("can we get this clear by Dec 14, 2026?")
    expect(body).not_to include("Goal Confidence")
    expect(body).not_to include("Also:")
  end

  it "mentions only the single top non-Clarity signal when Clarity is absent" do
    message = HealthNudges::Message.new(
      health_object: "protect_flow",
      organization: company,
      manager_teammate: manager,
      spotlight_stats: {
        total_employees: 1,
        healthy_count: 0,
        needs_attention_count: 1,
        current_steady_signals: 3,
        improved_signal_count: 0,
        total_signal_count: 5
      }
    )
    people = [
      {
        name: "Alex",
        worst_status: EngagementHealth::NEEDS_ATTENTION,
        attention_items: [
          {
            short_title: "Goal Confidence",
            status: EngagementHealth::NEEDS_ATTENTION,
            status_label: "Needs Attention",
            category: EngagementHealth::CATEGORY_GOAL_CONFIDENCE
          },
          {
            short_title: "OGOs Given",
            status: EngagementHealth::WARNING,
            status_label: "Warning",
            category: EngagementHealth::CATEGORY_OGO_GIVEN
          }
        ]
      }
    ]

    body = described_class.call(message: message, people: people)
    expect(body).to include("Alex: focus on Goal Confidence (Needs Attention).")
    expect(body).not_to include("OGOs Given")
    expect(body).not_to include("Also:")
  end
end
