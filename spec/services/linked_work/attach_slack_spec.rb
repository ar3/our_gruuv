# frozen_string_literal: true

require "rails_helper"

RSpec.describe LinkedWork::AttachSlack do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:company_teammate, organization: organization) }
  let(:goal) { create(:goal, creator: teammate, owner: teammate, company: organization) }
  let(:service) { instance_double(SlackListsService, lists_ready?: true) }

  before do
    create(
      :teammate_identity,
      :slack_search,
      teammate: teammate,
      raw_data: {
        "credentials" => {
          "token" => "xoxp-test",
          "scope" => "search:read,lists:read,lists:write,files:read",
          "token_type" => "user",
          "team_id" => "T123"
        }
      }
    )
    allow(SlackListsService).to receive(:new).with(teammate).and_return(service)
  end

  it "attaches a Slack List from a URL and caches status" do
    allow(service).to receive(:fetch_list).with("F111").and_return(
      success: true,
      list: { "id" => "F111", "title" => "Launch List", "permalink" => "https://app.slack.com/lists/T123/F111" }
    )

    result = described_class.new(
      goal: goal,
      teammate: teammate,
      url: "https://ourgruuv.slack.com/lists/T123/F111"
    ).call

    expect(result).to be_success
    linked_work = result.linked_work
    expect(linked_work.source).to eq("slack")
    expect(linked_work.object_type).to eq("project")
    expect(linked_work.title).to eq("Launch List")
    expect(linked_work).not_to be_completed
  end

  it "attaches a Slack List item from picker ids" do
    allow(service).to receive(:fetch_item).with("F111", "Rec222").and_return(
      success: true,
      item: {
        "id" => "Rec222",
        "list_id" => "F111",
        "fields" => [
          { "key" => "Title", "text" => "Write launch note" },
          { "key" => "Assignee", "text" => "Alex" },
          { "key" => "Due date", "date" => "2026-12-20" }
        ]
      },
      list: { "id" => "F111", "title" => "Launch List", "permalink" => "https://app.slack.com/lists/T123/F111" }
    )

    result = described_class.new(
      goal: goal,
      teammate: teammate,
      object_type: "task",
      external_id: "Rec222",
      parent_external_id: "F111"
    ).call

    expect(result).to be_success
    expect(result.linked_work.object_type).to eq("task")
    expect(result.linked_work.parent_external_id).to eq("F111")
    expect(result.linked_work.title).to eq("Write launch note")
    expect(result.linked_work.assignee_name).to eq("Alex")
    expect(result.linked_work.due_on).to eq(Date.new(2026, 12, 20))
  end

  it "asks to reconnect when the Slack token is missing List scopes" do
    teammate.slack_search_identity.update!(
      raw_data: teammate.slack_search_identity.raw_data.merge(
        "credentials" => teammate.slack_search_identity.raw_credentials.merge("scope" => "search:read")
      )
    )

    result = described_class.new(goal: goal, teammate: teammate, url: "https://ourgruuv.slack.com/lists/T123/F111").call

    expect(result).not_to be_success
    expect(result.error).to include("Reconnect Slack")
  end
end
