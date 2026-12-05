# frozen_string_literal: true

require "rails_helper"

RSpec.describe LinkedWork::AttachAsana do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:company_teammate, organization: organization) }
  let(:goal) { create(:goal, creator: teammate, owner: teammate, company: organization) }
  let(:service) { instance_double(AsanaService, authenticated?: true) }

  before do
    allow(AsanaService).to receive(:new).with(teammate).and_return(service)
  end

  it "attaches an Asana task from a URL and caches status" do
    allow(service).to receive(:fetch_task_details).with("222").and_return(
      success: true,
      task: {
        "gid" => "222",
        "name" => "Ship onboarding email",
        "completed" => false,
        "due_on" => "2026-12-20",
        "assignee" => { "name" => "Alex" },
        "permalink_url" => "https://app.asana.com/0/111/222",
        "projects" => [{ "gid" => "111" }]
      }
    )

    result = described_class.new(goal: goal, teammate: teammate, url: "https://app.asana.com/0/111/222").call

    expect(result).to be_success
    linked_work = result.linked_work
    expect(linked_work.title).to eq("Ship onboarding email")
    expect(linked_work.object_type).to eq("task")
    expect(linked_work.assignee_name).to eq("Alex")
    expect(linked_work.due_on).to eq(Date.new(2026, 12, 20))
    expect(linked_work).not_to be_completed
  end

  it "attaches an Asana project from picker ids" do
    allow(service).to receive(:fetch_project_details).with("111").and_return(
      success: true,
      project: {
        "gid" => "111",
        "name" => "Onboarding",
        "archived" => false,
        "completed" => false,
        "permalink_url" => "https://app.asana.com/0/111",
        "owner" => { "name" => "Riley" }
      }
    )

    result = described_class.new(goal: goal, teammate: teammate, object_type: "project", external_id: "111").call

    expect(result).to be_success
    expect(result.linked_work.object_type).to eq("project")
    expect(result.linked_work.title).to eq("Onboarding")
  end

  it "does not create a Goal for the attached work" do
    allow(service).to receive(:fetch_task_details).and_return(
      success: true,
      task: { "gid" => "222", "name" => "Do the thing", "completed" => true, "permalink_url" => "https://app.asana.com/0/0/222" }
    )

    goal
    expect {
      described_class.new(goal: goal, teammate: teammate, url: "https://app.asana.com/0/0/222").call
    }.to change(GoalLinkedWork, :count).by(1).and change(Goal, :count).by(0)
  end
end
