# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::GoalLinkedWorks", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) do
    person.company_teammates.find_or_create_by!(organization: organization) do |t|
      t.first_employed_at = nil
      t.last_terminated_at = nil
    end
  end
  let(:goal) { create(:goal, creator: teammate, owner: teammate, title: "Retention goal", started_at: 1.week.ago) }
  let(:asana_service) { instance_double(AsanaService, authenticated?: true) }

  before do
    PaperTrail.enabled = false
    teammate
    sign_in_as_teammate_for_request(person, organization)
    allow(AsanaService).to receive(:new).and_return(asana_service)
  end

  after { PaperTrail.enabled = true }

  describe "GET /organizations/:organization_id/goals/:id" do
    it "shows the Linked Work section on the goal page" do
      get organization_goal_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Linked Work")
      expect(response.body).to include("Attach existing Asana tasks or projects")
      expect(response.body).to include(new_organization_goal_goal_linked_work_path(organization, goal))
      expect(response.body).to include("No Linked Work yet")
    end

    it "shows cached Linked Work to anyone who can view the goal" do
      create(:goal_linked_work, goal: goal, title: "Rewrite welcome email", assignee_name: "Alex", completed: false)

      get organization_goal_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Rewrite welcome email")
      expect(response.body).to include("Open")
      expect(response.body).to include("Alex")
    end
  end

  describe "GET attach page" do
    it "renders paste URL and Asana picker results" do
      catalog = LinkedWork::AsanaCatalog::Result.new(
        success: true,
        projects: [{ "gid" => "111", "name" => "Onboarding project" }],
        tasks: [{ "gid" => "222", "name" => "Ship onboarding email" }]
      )
      allow(LinkedWork::AsanaCatalog).to receive(:new).and_return(instance_double(LinkedWork::AsanaCatalog, call: catalog))

      get new_organization_goal_goal_linked_work_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Attach Linked Work")
      expect(response.body).to include("Asana URL")
      expect(response.body).to include("Search Asana")
      expect(response.body).to include("Onboarding project")
      expect(response.body).to include("Ship onboarding email")
    end

    it "prompts to connect Asana when the viewer is not authenticated" do
      allow(asana_service).to receive(:authenticated?).and_return(false)

      get new_organization_goal_goal_linked_work_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Connect Asana to attach Linked Work")
      expect(response.body).to include("Connect Asana")
    end
  end

  describe "POST attach" do
    it "attaches an Asana task by URL and returns to the goal" do
      allow(asana_service).to receive(:fetch_task_details).with("222").and_return(
        success: true,
        task: {
          "gid" => "222",
          "name" => "Ship onboarding email",
          "completed" => false,
          "due_on" => "2026-12-20",
          "assignee" => { "name" => "Alex" },
          "permalink_url" => "https://app.asana.com/0/111/222"
        }
      )

      expect {
        post organization_goal_goal_linked_works_path(organization, goal), params: { url: "https://app.asana.com/0/111/222" }
      }.to change(GoalLinkedWork, :count).by(1)

      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
      follow_redirect!
      expect(response.body).to include("Ship onboarding email")
      expect(response.body).to include("Linked Work attached")
    end

    it "attaches an Asana project from the picker" do
      allow(asana_service).to receive(:fetch_project_details).with("111").and_return(
        success: true,
        project: {
          "gid" => "111",
          "name" => "Onboarding project",
          "archived" => false,
          "permalink_url" => "https://app.asana.com/0/111"
        }
      )

      post organization_goal_goal_linked_works_path(organization, goal), params: { object_type: "project", external_id: "111" }

      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
      expect(goal.goal_linked_works.last.object_type).to eq("project")
      expect(goal.goal_linked_works.last.title).to eq("Onboarding project")
    end
  end

  describe "refresh and unlink" do
    let!(:linked_work) { create(:goal_linked_work, goal: goal, external_id: "222", title: "Old title", completed: false) }

    it "refreshes cached status from Asana" do
      allow(asana_service).to receive(:fetch_task_details).with("222").and_return(
        success: true,
        task: {
          "gid" => "222",
          "name" => "Updated title",
          "completed" => true,
          "permalink_url" => "https://app.asana.com/0/0/222"
        }
      )

      post refresh_organization_goal_goal_linked_work_path(organization, goal, linked_work)

      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
      expect(linked_work.reload.title).to eq("Updated title")
      expect(linked_work).to be_completed
    end

    it "unlinks work without deleting a goal" do
      expect {
        delete organization_goal_goal_linked_work_path(organization, goal, linked_work)
      }.to change(GoalLinkedWork, :count).by(-1).and change(Goal, :count).by(0)

      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
    end
  end
end
