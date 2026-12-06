# frozen_string_literal: true

require "rails_helper"

RSpec.describe LinkedWork::AttachJira do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:company_teammate, organization: organization) }
  let(:goal) { create(:goal, creator: teammate, owner: teammate, company: organization) }
  let(:service) { instance_double(JiraService, work_ready?: true) }

  before do
    create(:teammate_identity, :jira, :jira_connected, teammate: teammate)
    allow(JiraService).to receive(:new).with(teammate).and_return(service)
  end

  it "attaches a Jira issue from a URL and caches status" do
    allow(service).to receive(:fetch_issue).with("OG-2", cloud_id: "cloud-1").and_return(
      success: true,
      issue: {
        "id" => "30000",
        "key" => "OG-2",
        "fields" => {
          "summary" => "Write launch note",
          "issuetype" => { "name" => "Story", "hierarchyLevel" => 0 },
          "status" => { "statusCategory" => { "key" => "new" } },
          "assignee" => { "displayName" => "Alex" },
          "duedate" => "2026-12-20",
          "project" => { "id" => "10000" }
        }
      }
    )

    result = described_class.new(
      goal: goal,
      teammate: teammate,
      url: "https://ourgruuv.atlassian.net/browse/OG-2"
    ).call

    expect(result).to be_success
    expect(result.linked_work.object_type).to eq("task")
    expect(result.linked_work.assignee_name).to eq("Alex")
    expect(result.linked_work.due_on).to eq(Date.new(2026, 12, 20))
  end

  it "attaches a Jira project from picker ids" do
    allow(service).to receive(:fetch_project).with("10000", cloud_id: "cloud-1").and_return(
      success: true,
      project: { "id" => "10000", "key" => "OG", "name" => "Launch Project", "archived" => false, "lead" => { "displayName" => "Riley" } }
    )

    result = described_class.new(goal: goal, teammate: teammate, object_type: "project", external_id: "10000").call

    expect(result).to be_success
    expect(result.linked_work.object_type).to eq("project")
    expect(result.linked_work.title).to eq("Launch Project")
  end

  it "asks to reconnect when the Jira identity has no work token" do
    teammate.jira_identity.update!(
      raw_data: teammate.jira_identity.raw_data.merge(
        "credentials" => teammate.jira_identity.raw_credentials.merge("scope" => "read:jira-user")
      )
    )

    result = described_class.new(goal: goal, teammate: teammate, url: "https://ourgruuv.atlassian.net/browse/OG-2").call

    expect(result).not_to be_success
    expect(result.error).to include("Reconnect Jira")
  end
end
