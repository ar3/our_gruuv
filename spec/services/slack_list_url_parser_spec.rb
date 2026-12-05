# frozen_string_literal: true

require "rails_helper"

RSpec.describe SlackListUrlParser do
  it "parses a List URL" do
    result = described_class.parse("https://ourgruuv.slack.com/lists/T123/F111")

    expect(result.object_type).to eq("project")
    expect(result.external_id).to eq("F111")
    expect(result.team_id).to eq("T123")
  end

  it "parses a List item URL" do
    result = described_class.parse("https://ourgruuv.slack.com/lists/T123/F111?record_id=Rec222")

    expect(result.object_type).to eq("task")
    expect(result.external_id).to eq("Rec222")
    expect(result.parent_external_id).to eq("F111")
  end
end
