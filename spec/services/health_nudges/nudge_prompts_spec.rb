# frozen_string_literal: true

require "rails_helper"

RSpec.describe HealthNudges::NudgePrompts do
  it "shares signal modules so OGO wording appears in overall and observations prompts" do
    overall = described_class.system_instructions("protect_flow")
    observations = described_class.system_instructions("observations_health")
    goals = described_class.system_instructions("goals_health")

    expect(overall).to include("OGOs Given")
    expect(observations).to include("OGOs Given")
    expect(overall).to include("Clarity Check-ins outrank")
    expect(overall).to include("One signal only per person")
    expect(overall).not_to include("top 2")
    expect(observations).not_to include("Clarity Check-ins outrank")
    expect(goals).to include("Goal Confidence")
    expect(goals).not_to include("OGOs Given")
    expect(described_class::PROMPT_VERSION).to match(/\A\d+\.\d{8}\.\d+\z/)
    expect(overall).to include("3-step check-in")
    expect(overall).to include("waiting_on_manager_count")
    expect(described_class.system_instructions("check_ins_health")).to include("ready_to_review_together_count")
    expect(goals).not_to include("3-step check-in")
  end
end
