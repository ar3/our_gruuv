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

  it "adds concise Clarity waiting counts on Overall Health when the line is about Clarity" do
    report = create(:company_teammate, organization: company)
    EngagementHealthStatus.create!(
      teammate: report,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Assignment",
      entity_id: 11,
      status: EngagementHealth::NEEDS_ATTENTION,
      inputs: {
        "name" => "Support Desk",
        "open_employee_completed" => true,
        "open_manager_completed" => false
      },
      computed_at: Time.current
    )
    EngagementHealthStatus.create!(
      teammate: report,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Assignment",
      entity_id: 12,
      status: EngagementHealth::WARNING,
      inputs: {
        "name" => "Onboarding",
        "open_employee_completed" => true,
        "open_manager_completed" => false
      },
      computed_at: Time.current
    )
    EngagementHealthStatus.create!(
      teammate: report,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Assignment",
      entity_id: 13,
      status: EngagementHealth::HEALTHY,
      inputs: {
        "name" => "Healthy Early",
        "open_employee_completed" => true,
        "open_manager_completed" => false
      },
      computed_at: Time.current
    )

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
        teammate_id: report.id,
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
          }
        ]
      }
    ]

    body = described_class.call(message: message, people: people)
    expect(body).to include(
      "Alex: Check in on the Assignment Support Desk — 2 waiting on you — can we get this clear by Dec 14, 2026?"
    )
    expect(body).not_to include("Support Desk,")
    expect(body).not_to include("Healthy Early")
  end

  it "does not add Clarity waiting counts on Overall Health when the line is not about Clarity" do
    report = create(:company_teammate, organization: company)
    EngagementHealthStatus.create!(
      teammate: report,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Assignment",
      entity_id: 21,
      status: EngagementHealth::WARNING,
      inputs: {
        "name" => "Support Desk",
        "open_employee_completed" => true,
        "open_manager_completed" => false
      },
      computed_at: Time.current
    )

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
        teammate_id: report.id,
        worst_status: EngagementHealth::NEEDS_ATTENTION,
        attention_items: [
          {
            short_title: "Goal Confidence",
            status: EngagementHealth::NEEDS_ATTENTION,
            status_label: "Needs Attention",
            category: EngagementHealth::CATEGORY_GOAL_CONFIDENCE
          },
          {
            short_title: "Clarity Check-ins",
            status: EngagementHealth::WARNING,
            status_label: "Warning",
            category: EngagementHealth::CATEGORY_REQUIRED_CLARITY
          }
        ]
      }
    ]

    body = described_class.call(message: message, people: people)
    expect(body).to include("Alex: focus on Goal Confidence (Needs Attention).")
    expect(body).not_to include("waiting on you")
  end

  it "adds concise Clarity waiting counts on Check-ins Health suggested body" do
    report = create(:company_teammate, organization: company)
    EngagementHealthStatus.create!(
      teammate: report,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Assignment",
      entity_id: 31,
      status: EngagementHealth::NEEDS_ATTENTION,
      inputs: {
        "name" => "Support Desk",
        "open_employee_completed" => false,
        "open_manager_completed" => true
      },
      computed_at: Time.current
    )
    EngagementHealthStatus.create!(
      teammate: report,
      organization: company,
      level: "item",
      category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
      entity_type: "Position",
      entity_id: 32,
      status: EngagementHealth::WARNING,
      inputs: {
        "name" => "Current position",
        "open_employee_completed" => true,
        "open_manager_completed" => true
      },
      computed_at: Time.current
    )

    message = HealthNudges::Message.new(
      health_object: "check_ins_health",
      organization: company,
      manager_teammate: manager,
      spotlight_stats: {
        total_employees: 1,
        healthy_count: 0,
        needs_attention_count: 1
      }
    )
    people = [
      {
        name: "Alex",
        teammate_id: report.id,
        worst_status: EngagementHealth::NEEDS_ATTENTION,
        attention_items: [
          {
            short_title: "Clarity Check-ins",
            status: EngagementHealth::NEEDS_ATTENTION,
            status_label: "Needs Attention",
            category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
            opportunity: {
              before: "",
              link_text: "Clarity actions ... Healthy: 1, Warning: 1, Needs Attention: 1 (33.0% clear).",
              after: ""
            }
          }
        ]
      }
    ]

    body = described_class.call(message: message, people: people)
    expect(body).to include("1 waiting on Alex")
    expect(body).to include("1 ready to review together")
    expect(body).not_to include("waiting on you")
  end
end
