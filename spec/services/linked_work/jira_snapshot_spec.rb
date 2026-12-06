# frozen_string_literal: true

require "rails_helper"

RSpec.describe LinkedWork::JiraSnapshot do
  it "stores epics as their own object type" do
    snapshot = described_class.from_issue(
      {
        "id" => "20000",
        "key" => "OG-1",
        "fields" => {
          "summary" => "Launch epic",
          "issuetype" => { "name" => "Epic", "hierarchyLevel" => 1 },
          "status" => { "statusCategory" => { "key" => "indeterminate", "name" => "In Progress" } },
          "assignee" => { "displayName" => "Alex" },
          "duedate" => "2026-12-20",
          "project" => { "id" => "10000" }
        }
      },
      site_url: "https://ourgruuv.atlassian.net"
    )

    expect(snapshot[:object_type]).to eq("epic")
    expect(snapshot[:completed]).to be false
    expect(snapshot[:url]).to eq("https://ourgruuv.atlassian.net/browse/OG-1")
  end

  it "marks an issue done when the status category is Done" do
    snapshot = described_class.from_issue(
      {
        "id" => "30000",
        "key" => "OG-2",
        "fields" => {
          "summary" => "Write launch note",
          "issuetype" => { "name" => "Story", "hierarchyLevel" => 0 },
          "status" => { "statusCategory" => { "key" => "done", "name" => "Done" } }
        }
      },
      site_url: "https://ourgruuv.atlassian.net"
    )

    expect(snapshot[:object_type]).to eq("task")
    expect(snapshot[:completed]).to be true
  end

  it "marks a project done when it is archived" do
    snapshot = described_class.from_project(
      { "id" => "10000", "key" => "OG", "name" => "Launch Project", "archived" => true },
      site_url: "https://ourgruuv.atlassian.net"
    )

    expect(snapshot[:object_type]).to eq("project")
    expect(snapshot[:completed]).to be true
  end
end
