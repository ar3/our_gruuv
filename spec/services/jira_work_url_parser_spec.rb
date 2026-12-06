# frozen_string_literal: true

require "rails_helper"

RSpec.describe JiraWorkUrlParser do
  it "parses a Jira issue browse URL" do
    result = described_class.parse("https://ourgruuv.atlassian.net/browse/OG-123")

    expect(result.object_type).to eq("task")
    expect(result.external_id).to eq("OG-123")
    expect(result.host).to eq("ourgruuv.atlassian.net")
  end

  it "parses a selected issue on a board URL" do
    result = described_class.parse("https://ourgruuv.atlassian.net/jira/software/c/projects/OG/boards/1?selectedIssue=OG-9")

    expect(result.object_type).to eq("task")
    expect(result.external_id).to eq("OG-9")
  end

  it "parses a Jira project URL" do
    result = described_class.parse("https://ourgruuv.atlassian.net/jira/software/c/projects/OG/issues")

    expect(result.object_type).to eq("project")
    expect(result.external_id).to eq("OG")
  end
end
