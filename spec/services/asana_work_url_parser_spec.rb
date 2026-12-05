# frozen_string_literal: true

require "rails_helper"

RSpec.describe AsanaWorkUrlParser do
  it "parses a classic task URL" do
    result = described_class.parse("https://app.asana.com/0/111/222")

    expect(result.object_type).to eq("task")
    expect(result.external_id).to eq("222")
    expect(result.project_id).to eq("111")
  end

  it "parses a project URL" do
    result = described_class.parse("https://app.asana.com/0/111/list")

    expect(result.object_type).to eq("project")
    expect(result.external_id).to eq("111")
  end

  it "parses a modern task URL" do
    result = described_class.parse("https://app.asana.com/1/999/project/111/task/222")

    expect(result.object_type).to eq("task")
    expect(result.external_id).to eq("222")
    expect(result.project_id).to eq("111")
  end

  it "returns nil for non-Asana URLs" do
    expect(described_class.parse("https://example.com/task/1")).to be_nil
  end
end
