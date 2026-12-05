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
      expect(response.body).to include("Attach existing work from a connected system")
      expect(response.body).to include(new_organization_goal_goal_linked_work_path(organization, goal))
      expect(response.body).not_to include("Change work system")
      expect(response.body).to include("No Linked Work yet")
    end

    it "hides the chooser from viewers who cannot edit the goal" do
      viewer_person = create(:person)
      viewer_person.company_teammates.find_or_create_by!(organization: organization) do |t|
        t.first_employed_at = nil
        t.last_terminated_at = nil
      end
      goal.update!(privacy_level: "everyone_in_company", edit_check_in_permission: "only_creator_and_owner")
      sign_in_as_teammate_for_request(viewer_person, organization)

      get organization_goal_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Linked Work")
      expect(response.body).not_to include("Attach Linked Work")

      get new_organization_goal_goal_linked_work_path(organization, goal)
      expect(response).not_to have_http_status(:success)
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

  describe "GET chooser page" do
    it "lists Asana, coming soon systems, and the work-system form" do
      get new_organization_goal_goal_linked_work_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Where does this work live?")
      expect(response.body).to include(asana_organization_goal_goal_linked_works_path(organization, goal))
      expect(response.body).to include(slack_organization_goal_goal_linked_works_path(organization, goal))
      expect(response.body).to include("Coming soon")
      expect(response.body).to include("Slack")
      expect(response.body).to include("Attach an existing Slack List or List item")
      expect(response.body).to include("OG Tasks")
      expect(response.body).to include("Need a simple list of tasks without a new software... Give OG Tasks a try")
      expect(response.body).to include("Jira")
      expect(response.body.index("Slack")).to be < response.body.index("OG Tasks")
      expect(response.body.index("OG Tasks")).to be < response.body.index("Jira")
      expect(response.body).to include("None of those? What do you use?")
      expect(response.body).to include("Save what we use")
      expect(response.body).not_to include("You previously told us")
    end

    it "shows the previous work-system answer above the form" do
      create(
        :interest_submission,
        person: person,
        source_page: "goal_linked_work",
        current_solution: "Monday, Notion"
      )

      get new_organization_goal_goal_linked_work_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("You previously told us")
      expect(response.body).to include("Monday, Notion")
    end
  end

  describe "POST work system interest" do
    it "creates an interest submission for the current person" do
      expect {
        post interest_organization_goal_goal_linked_works_path(organization, goal),
             params: { systems: %w[monday other], other_text: "Notion" }
      }.to change(InterestSubmission, :count).by(1)

      submission = InterestSubmission.last
      expect(submission.person).to eq(person)
      expect(submission.source_page).to eq("goal_linked_work")
      expect(submission.current_solution).to include("Monday")
      expect(submission.current_solution).to include("Notion")
      expect(response).to redirect_to(new_organization_goal_goal_linked_work_path(organization, goal))
      follow_redirect!
      expect(response.body).to include("You previously told us")
      expect(response.body).to include("Monday")
      expect(response.body).to include("Notion")
    end
  end

  describe "GET Slack attach page" do
    it "prompts to connect Slack when there is no user token" do
      get slack_organization_goal_goal_linked_works_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Connect Slack to attach Linked Work")
      expect(response.body).to include("Connect Slack")
    end

    it "prompts to reconnect when the Slack token is missing List scopes" do
      create(:teammate_identity, :slack_search, teammate: teammate)

      get slack_organization_goal_goal_linked_works_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Reconnect Slack to link Lists")
      expect(response.body).to include("Reconnect Slack")
    end

    it "renders paste URL and Slack List picker results" do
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
      catalog = LinkedWork::SlackCatalog::Result.new(
        success: true,
        lists: [{ "id" => "F111", "title" => "Launch List" }],
        items: [{ "id" => "Rec222", "title" => "Write launch note", "list_id" => "F111", "list_name" => "Launch List" }]
      )
      allow(LinkedWork::SlackCatalog).to receive(:new).and_return(instance_double(LinkedWork::SlackCatalog, call: catalog))

      get slack_organization_goal_goal_linked_works_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Attach Slack Linked Work")
      expect(response.body).to include("Slack List URL")
      expect(response.body).to include("Launch List")
      expect(response.body).to include("Write launch note")
    end
  end

  describe "POST Slack attach" do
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
    end

    it "attaches a Slack List by URL" do
      service = instance_double(SlackListsService, lists_ready?: true)
      allow(SlackListsService).to receive(:new).and_return(service)
      allow(service).to receive(:fetch_list).with("F111").and_return(
        success: true,
        list: { "id" => "F111", "title" => "Launch List", "permalink" => "https://app.slack.com/lists/T123/F111" }
      )

      expect {
        post organization_goal_goal_linked_works_path(organization, goal),
             params: { source: "slack", url: "https://ourgruuv.slack.com/lists/T123/F111" }
      }.to change(GoalLinkedWork, :count).by(1)

      linked_work = goal.goal_linked_works.last
      expect(linked_work.source).to eq("slack")
      expect(linked_work.object_type).to eq("project")
      expect(linked_work.title).to eq("Launch List")
      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
    end

    it "attaches a Slack List item by URL" do
      service = instance_double(SlackListsService, lists_ready?: true)
      allow(SlackListsService).to receive(:new).and_return(service)
      allow(service).to receive(:fetch_item).with("F111", "Rec222").and_return(
        success: true,
        item: {
          "id" => "Rec222",
          "list_id" => "F111",
          "archived" => false,
          "fields" => [{ "key" => "Title", "text" => "Write launch note" }, { "key" => "Status", "text" => "Open" }]
        },
        list: { "id" => "F111", "title" => "Launch List", "permalink" => "https://app.slack.com/lists/T123/F111" }
      )

      expect {
        post organization_goal_goal_linked_works_path(organization, goal),
             params: { source: "slack", url: "https://ourgruuv.slack.com/lists/T123/F111?record_id=Rec222" }
      }.to change(GoalLinkedWork, :count).by(1)

      linked_work = goal.goal_linked_works.last
      expect(linked_work.source).to eq("slack")
      expect(linked_work.object_type).to eq("task")
      expect(linked_work.parent_external_id).to eq("F111")
      expect(linked_work.title).to eq("Write launch note")
      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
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

      get asana_organization_goal_goal_linked_works_path(organization, goal)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Attach Asana Linked Work")
      expect(response.body).to include("Asana URL")
      expect(response.body).to include("Search Asana")
      expect(response.body).to include("Onboarding project")
      expect(response.body).to include("Ship onboarding email")
    end

    it "prompts to connect Asana when the viewer is not authenticated" do
      allow(asana_service).to receive(:authenticated?).and_return(false)

      get asana_organization_goal_goal_linked_works_path(organization, goal)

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

    it "refreshes cached status from Slack Lists" do
      linked_work.update!(
        source: "slack",
        object_type: "task",
        external_id: "Rec222",
        parent_external_id: "F111",
        title: "Old Slack title"
      )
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
      service = instance_double(SlackListsService, lists_ready?: true)
      allow(SlackListsService).to receive(:new).and_return(service)
      allow(service).to receive(:fetch_item).with("F111", "Rec222").and_return(
        success: true,
        item: {
          "id" => "Rec222",
          "list_id" => "F111",
          "archived" => true,
          "fields" => [{ "key" => "Title", "text" => "Updated Slack title" }]
        },
        list: { "id" => "F111", "title" => "Launch List", "permalink" => "https://app.slack.com/lists/T123/F111" }
      )

      post refresh_organization_goal_goal_linked_work_path(organization, goal, linked_work)

      expect(response).to redirect_to(organization_goal_path(organization, goal, anchor: "linked-work"))
      expect(linked_work.reload.title).to eq("Updated Slack title")
      expect(linked_work).to be_completed
    end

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
