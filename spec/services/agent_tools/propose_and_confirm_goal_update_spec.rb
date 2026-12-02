# frozen_string_literal: true

require "rails_helper"

RSpec.describe "AgentTools goal update propose/confirm", type: :service do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization) }
  let(:context) do
    AgentTools::Context.new(
      organization: organization,
      person: person,
      company_teammate: teammate,
      mutation_gate: :tool_pending
    )
  end
  let(:goal) do
    create(:goal, :active, creator: teammate, owner: teammate, company: organization, title: "Original")
  end
  let(:goal_path) { AgentTools::RecordPaths.goal_path(context, goal) }
  let(:memory_cache) { ActiveSupport::Cache::MemoryStore.new }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    allow(Rails).to receive(:cache).and_return(memory_cache)
  end

  it "does not persist until confirm_goal_change" do
    proposed = AgentTools::ProposeGoalUpdate.call(
      context: context,
      goal_path: goal_path,
      title: "Renamed"
    )

    expect(proposed.ok?).to be(true), -> { proposed.error.inspect }
    expect(proposed.data[:needs_confirmation]).to be(true)
    expect(proposed.data[:change_token]).to be_present
    expect(goal.reload.title).to eq("Original")

    confirmed = AgentTools::ConfirmGoalChange.call(
      context: context,
      change_token: proposed.data[:change_token]
    )

    expect(confirmed.ok?).to be(true), -> { confirmed.error.inspect }
    expect(goal.reload.title).to eq("Renamed")
  end

  it "adds parent links on confirm" do
    parent = create(:goal, :active, creator: teammate, owner: teammate, company: organization, title: "Parent")
    parent_path = AgentTools::RecordPaths.goal_path(context, parent)

    proposed = AgentTools::ProposeGoalUpdate.call(
      context: context,
      goal_path: goal_path,
      add_parent_paths: [parent_path]
    )
    expect(proposed.ok?).to be(true), -> { proposed.error.inspect }

    confirmed = AgentTools::ConfirmGoalChange.call(
      context: context,
      change_token: proposed.data[:change_token]
    )
    expect(confirmed.ok?).to be(true), -> { confirmed.error.inspect }
    expect(goal.reload.linking_goals).to include(parent)
  end

  it "rejects an invalid or expired change_token" do
    result = AgentTools::ConfirmGoalChange.call(context: context, change_token: "nope")
    expect(result.ok?).to be(false)
    expect(result.error_code).to eq("validation_failed")
  end

  describe "Progressive Outcome structured fields" do
    let(:draft_goal) do
      create(
        :goal,
        :draft,
        creator: teammate,
        owner: teammate,
        company: organization,
        title: "Retention from 50% to [60|70|80]%",
        goal_type: "progressive_outcome",
        outcome_baseline: 50,
        outcome_commit: 60,
        outcome_stretch: 70,
        outcome_transform: 80,
        outcome_unit: "%",
        progressive_current_aim: "commit"
      )
    end
    let(:draft_path) { AgentTools::RecordPaths.goal_path(context, draft_goal) }

    it "updates outcome bands on a draft and locks manual edit" do
      proposed = AgentTools::ProposeGoalUpdate.call(
        context: context,
        goal_path: draft_path,
        outcome_commit: "65",
        outcome_stretch: "75",
        progressive_current_aim: "stretch"
      )
      expect(proposed.ok?).to be(true), -> { proposed.error.inspect }
      expect(draft_goal.reload.outcome_commit).to eq(BigDecimal("60"))

      confirmed = AgentTools::ConfirmGoalChange.call(
        context: context,
        change_token: proposed.data[:change_token]
      )
      expect(confirmed.ok?).to be(true), -> { confirmed.error.inspect }

      draft_goal.reload
      expect(draft_goal.outcome_commit).to eq(BigDecimal("65"))
      expect(draft_goal.outcome_stretch).to eq(BigDecimal("75"))
      expect(draft_goal.progressive_current_aim).to eq("stretch")
      expect(draft_goal.outcome_fields_manually_edited_at).to be_present
    end

    it "converts a draft to progressive_outcome with structured fields" do
      plain_draft = create(
        :goal,
        :draft,
        :quantitative_key_result,
        creator: teammate,
        owner: teammate,
        company: organization,
        title: "Ship the metric"
      )
      path = AgentTools::RecordPaths.goal_path(context, plain_draft)

      proposed = AgentTools::ProposeGoalUpdate.call(
        context: context,
        goal_path: path,
        goal_type: "progressive_outcome",
        outcome_baseline: "10",
        outcome_commit: "20",
        outcome_stretch: "30",
        outcome_transform: "40",
        outcome_unit: "pp",
        progressive_current_aim: "commit"
      )
      expect(proposed.ok?).to be(true), -> { proposed.error.inspect }

      confirmed = AgentTools::ConfirmGoalChange.call(
        context: context,
        change_token: proposed.data[:change_token]
      )
      expect(confirmed.ok?).to be(true), -> { confirmed.error.inspect }

      plain_draft.reload
      expect(plain_draft.goal_type).to eq("progressive_outcome")
      expect(plain_draft.outcome_commit).to eq(BigDecimal("20"))
      expect(plain_draft.outcome_unit).to eq("pp")
      expect(plain_draft.outcome_fields_manually_edited_at).to be_present
    end

    it "rejects Progressive Outcome field updates on a started goal" do
      started = create(
        :goal,
        :active,
        creator: teammate,
        owner: teammate,
        company: organization,
        title: "Live retention from 50% to [60|70|80]%",
        goal_type: "progressive_outcome",
        outcome_commit: 60,
        outcome_stretch: 70,
        outcome_transform: 80,
        outcome_unit: "%",
        progressive_current_aim: "commit"
      )
      path = AgentTools::RecordPaths.goal_path(context, started)

      result = AgentTools::ProposeGoalUpdate.call(
        context: context,
        goal_path: path,
        outcome_commit: "66"
      )
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("validation_failed")
      expect(result.error).to match(/draft/i)
      expect(started.reload.outcome_commit).to eq(BigDecimal("60"))
    end

    it "rejects outcome fields without progressive_outcome type" do
      plain_draft = create(
        :goal,
        :draft,
        :quantitative_key_result,
        creator: teammate,
        owner: teammate,
        company: organization,
        title: "No type change"
      )
      path = AgentTools::RecordPaths.goal_path(context, plain_draft)

      result = AgentTools::ProposeGoalUpdate.call(
        context: context,
        goal_path: path,
        outcome_commit: "20"
      )
      expect(result.ok?).to be(false)
      expect(result.error_code).to eq("validation_failed")
      expect(result.error).to match(/progressive_outcome/i)
    end

    it "rejects confirm if the draft was started after propose" do
      proposed = AgentTools::ProposeGoalUpdate.call(
        context: context,
        goal_path: draft_path,
        outcome_commit: "68"
      )
      expect(proposed.ok?).to be(true), -> { proposed.error.inspect }

      draft_goal.update!(started_at: Time.current)

      confirmed = AgentTools::ConfirmGoalChange.call(
        context: context,
        change_token: proposed.data[:change_token]
      )
      expect(confirmed.ok?).to be(false)
      expect(confirmed.error_code).to eq("validation_failed")
      expect(draft_goal.reload.outcome_commit).to eq(BigDecimal("60"))
    end
  end
end
