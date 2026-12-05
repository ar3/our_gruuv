# frozen_string_literal: true

require "rails_helper"

RSpec.describe LinkedWork::RecordWorkSystemInterest do
  let(:person) { create(:person) }

  it "creates an interest submission for the person" do
    result = described_class.new(person: person, systems: %w[jira other], other_text: "Basecamp").call

    expect(result).to be_success
    submission = result.interest_submission
    expect(submission.person).to eq(person)
    expect(submission.source_page).to eq("goal_linked_work")
    expect(submission.current_solution).to include("Jira")
    expect(submission.current_solution).to include("Basecamp")
  end

  it "requires at least one system or other text" do
    result = described_class.new(person: person, systems: [], other_text: "").call

    expect(result).not_to be_success
    expect(InterestSubmission.count).to eq(0)
  end
end
