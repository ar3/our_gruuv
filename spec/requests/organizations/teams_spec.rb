# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Organizations::Teams (edit page)', type: :request do
  let(:organization) { create(:organization, name: 'Test Company') }
  let(:person) { create(:person) }
  let(:team) { create(:team, company: organization, name: 'Engineering') }

  # Teammate who can update teams (policy: can_manage_departments_and_teams or team member)
  let(:teammate) do
    create(:teammate, person: person, organization: organization,
           first_employed_at: 1.year.ago, last_terminated_at: nil,
           can_manage_departments_and_teams: true)
  end

  before do
    teammate
    sign_in_as_teammate_for_request(person, organization)
  end

  describe 'GET /organizations/:organization_id/teams/:id/edit' do
    let(:edit_path) { edit_organization_team_path(organization, team) }

    it 'returns http success' do
      get edit_path
      expect(response).to have_http_status(:success)
    end

    it 'renders the edit team page' do
      get edit_path
      expect(response.body).to include('Edit Team')
      expect(response.body).to include('Team Name')
      expect(response.body).to include(team.name)
      expect(response.body).to include('Update Team')
      expect(response.body).to include(organization_team_path(organization, team))
      expect(response.body).to include('Profile picture')
      expect(response.body).to include('Team type')
      expect(response.body).to include('Long-lived')
      expect(response.body).to include('Short-lived')
    end

    it 'includes department select when organization has departments' do
      dept = create(:department, company: organization, name: 'Engineering')
      get edit_path
      expect(response.body).to include('Department')
      expect(response.body).to include('Company-wide (no department)')
      expect(response.body).to include(dept.display_name)
    end

    it 'includes form that submits to team update path' do
      get edit_path
      expect(response.body).to include(organization_team_path(organization, team))
    end

    context 'when company has Slack configured and has Slack channels' do
      let!(:slack_config) { create(:slack_configuration, organization: organization) }
      let!(:slack_channel1) do
        create(:third_party_object, :slack_channel, organization: organization,
               third_party_id: 'C111', display_name: '#general')
      end
      let!(:slack_channel2) do
        create(:third_party_object, :slack_channel, organization: organization,
               third_party_id: 'C222', display_name: '#engineering')
      end

      before do
        allow(SlackService).to receive(:new).with(kind_of(Organization)).and_return(instance_double(SlackService))
      end

      it 'returns http success' do
        get edit_path
        expect(response).to have_http_status(:success)
      end

      it 'renders the Slack channel for huddles select' do
        get edit_path
        expect(response.body).to include('Slack channel for huddles')
        expect(response.body).to include('#general')
        expect(response.body).to include('#engineering')
        expect(response.body).to include('notifications will be posted to this channel')
        expect(response.body).to include('Channels already used by other teams are disabled')
      end

      it 'includes channel option values for the select' do
        get edit_path
        expect(response.body).to include('C111')
        expect(response.body).to include('C222')
      end

      context 'when another team already uses a channel' do
        let!(:other_team) { create(:team, company: organization, name: 'Product') }

        before do
          other_team.third_party_object_associations.create!(
            third_party_object: slack_channel1,
            association_type: 'huddle_channel'
          )
        end

        it 'still renders the edit page with both channels listed' do
          get edit_path
          expect(response).to have_http_status(:success)
          expect(response.body).to include('Slack channel for huddles')
          expect(response.body).to include('#general')
          expect(response.body).to include('#engineering')
        end
      end
    end

    context 'when company does not have Slack configured' do
      it 'returns http success' do
        get edit_path
        expect(response).to have_http_status(:success)
      end

      it 'renders the edit form without the Slack channel select' do
        get edit_path
        expect(response.body).to include('Edit Team')
        expect(response.body).to include('Team Name')
        expect(response.body).not_to include('Slack channel for huddles')
      end
    end

    context 'when company has Slack config but no channels synced yet' do
      let!(:slack_config) { create(:slack_configuration, organization: organization) }

      before do
        allow(SlackService).to receive(:new).with(kind_of(Organization)).and_return(instance_double(SlackService))
      end

      it 'returns http success' do
        get edit_path
        expect(response).to have_http_status(:success)
      end

      it 'does not show the Slack channel select when channels list is empty' do
        get edit_path
        # @slack_channels is loaded but empty, so the form partial condition
        # team.persisted? && @slack_channels.present? is false - no select shown
        expect(response.body).to include('Edit Team')
        expect(response.body).not_to include('Slack channel for huddles')
      end
    end

    context 'when not signed in' do
      before { sign_out_teammate_for_request }

      it 'redirects to root path' do
        get edit_path
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(login_path)
      end
    end
  end

  describe 'POST /organizations/:organization_id/teams' do
    it 'creates a team with department_id when provided' do
      dept = create(:department, company: organization, name: 'Engineering')
      expect {
        post organization_teams_path(organization), params: { team: { name: 'New Team', department_id: dept.id } }
      }.to change(Team, :count).by(1)
      expect(response).to have_http_status(:redirect)
      created = Team.find_by(name: 'New Team', company: organization)
      expect(created.department_id).to eq(dept.id)
    end
  end

  describe 'PATCH /organizations/:organization_id/teams/:id' do
    let(:update_path) { organization_team_path(organization, team) }

    it 'updates the team name and redirects to team show' do
      patch update_path, params: { team: { name: 'Updated Team Name' } }
      expect(response).to have_http_status(:redirect)
      expect(response).to redirect_to(organization_team_path(organization, team.reload))
      expect(team.name).to eq('Updated Team Name')
    end

    context 'when company has Slack configured' do
      let!(:slack_config) { create(:slack_configuration, organization: organization) }
      let!(:slack_channel) do
        create(:third_party_object, :slack_channel, organization: organization,
               third_party_id: 'C999', display_name: '#huddles')
      end

      it 'updates huddle_channel_id and redirects' do
        patch update_path, params: {
          team: { name: team.name, huddle_channel_id: slack_channel.third_party_id }
        }
        expect(response).to have_http_status(:redirect)
        expect(response).to redirect_to(organization_team_path(organization, team.reload))
        expect(team.huddle_channel_id).to eq(slack_channel.third_party_id)
      end

      it 'clears huddle_channel_id when passed blank' do
        team.third_party_object_associations.create!(
          third_party_object: slack_channel,
          association_type: 'huddle_channel'
        )
        expect(team.reload.huddle_channel_id).to eq(slack_channel.third_party_id)

        patch update_path, params: { team: { name: team.name, huddle_channel_id: '' } }
        expect(response).to have_http_status(:redirect)
        expect(team.reload.huddle_channel_id).to be_nil
      end
    end

    it 'updates department_id when provided' do
      dept = create(:department, company: organization, name: 'Product')
      patch update_path, params: { team: { name: team.name, department_id: dept.id } }
      expect(response).to have_http_status(:redirect)
      expect(team.reload.department_id).to eq(dept.id)
    end

    it 'clears department when department_id is blank' do
      dept = create(:department, company: organization, name: 'Product')
      team.update!(department_id: dept.id)
      patch update_path, params: { team: { name: team.name, department_id: '' } }
      expect(response).to have_http_status(:redirect)
      expect(team.reload.department_id).to be_nil
    end
  end

  describe 'GET /organizations/:organization_id/teams' do
    it 'groups teams by department with No Department section' do
      team_no_dept = create(:team, company: organization, name: 'Standalone', department_id: nil)
      dept = create(:department, company: organization, name: 'Engineering')
      team_in_dept = create(:team, company: organization, name: 'Backend', department: dept)
      get organization_teams_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('No Department')
      expect(response.body).to include(dept.display_name)
      expect(response.body).to include(team_no_dept.name)
      expect(response.body).to include(team_in_dept.name)
      expect(response.body).to include(organization_department_path(organization, dept))
      expect(response.body).to include("Switch object")
      expect(response.body).to include("Switch page type")
      expect(response.body).to include("teamsListPageHelp")
      expect(response.body).to include(organization_teams_health_path(organization))
      expect(response.body).to include(organization_insights_teams_path(organization))
      expect(response.body).to include("Customize View")
      expect(response.body).to include("Modify Filters")
      expect(response.body).to include("btn-group-xs")
      expect(response.body).to include("spotlight-footer-quick-filter")
      expect(response.body).to include("Show all Teams")
      expect(response.body).to include("Show Just My Teams")
      expect(response.body).to include("popovertarget=")
      expect(response.body).to include('popover="auto"')
      expect(response.body).to include("spotlight-footer-popover")
      expect(response.body).to include("Goals-focused with team listed")
      expect(response.body).to include("Quick View")
      expect(response.body).to include("Outcomes-focused with assignments")
      expect(response.body).to include("Started Team Goals")
      expect(assigns(:view_style)).to eq("goals_grouped")
      expect(response.body).not_to include("teams-quick-view-layout")
      expect(response.body).to include("Long-lived and short-lived")
      expect(response.body).to include("All team types")
      expect(response.body).to include("Team types:")
      expect(response.body).to include("Filters:")
      expect(response.body).to include("team-sort-direction")
      expect(response.body).not_to include(">Direction:<")
      expect(response.body).not_to include("Same filters can be set in")
      expect(response.body).to include(organization_team_path(organization, team_in_dept))
      expect(response.body).not_to include(edit_organization_team_path(organization, team_in_dept))
      expect(response.body).not_to include(">Actions<")
    end

    it "toggles sort direction from the spotlight footer while preserving filters" do
      get organization_teams_path(organization, member_of: "me", team_types: "all", direction: "asc")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("team-sort-direction")
      expect(response.body).to include("Just my teams")
      expect(response.body).to include("All team types")
      expect(response.body).to match(/direction=desc/)
      expect(response.body).to include("Modify Filters")
    end

    it "hides administrative team types by default and shows mixed-view type badges" do
      special = create(:team, :library_co_owners, company: organization, name: "Library Co-owners Bench")
      short_lived = create(:team, :short_lived, company: organization, name: "Launch Crew")
      get organization_teams_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).not_to include(special.name)
      expect(response.body).to include(short_lived.name)
      expect(response.body).to include("Long-lived")
      expect(response.body).to include("Short-lived")

      get organization_teams_path(organization, team_types: "all")
      expect(response.body).to include(special.name)
      expect(response.body).to include("Library co-owners")
      expect(response.body).to include("All team types")

      get organization_teams_path(organization, team_types: "library_co_owners")
      expect(response.body).to include(special.name)
      expect(response.body).to include("Library co-owners only")
      expect(response.body).not_to include(short_lived.name)
    end

    it "lists a custom checkbox mix of team types" do
      long_lived = create(:team, company: organization, name: "Standing Squad")
      library = create(:team, :library_co_owners, company: organization, name: "Doc owners")
      create(:team, :short_lived, company: organization, name: "Launch Crew")

      get organization_teams_path(organization, team_types: %w[long_lived library_co_owners])
      expect(response).to have_http_status(:success)
      expect(response.body).to include(long_lived.name)
      expect(response.body).to include(library.name)
      expect(response.body).not_to include("Launch Crew")
      expect(response.body).to include("Custom team types")
      expect(response.body).to include("Long-lived")
      expect(response.body).to include("Library co-owners")
    end

    it "renders the huddle-focused view" do
      team
      get organization_teams_path(organization, view: "huddle_grouped")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Huddle-focused with team listed")
      expect(response.body).to include("Huddle")
      expect(response.body).to include(team.name)
      expect(response.body).not_to include("People-focused")
      expect(response.body).not_to include("· Flat")
    end

    it "renders outcomes and other catalog views" do
      team
      get organization_teams_path(organization, view: "outcomes_grouped")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Outcomes-focused with team listed")
      expect(response.body).to include("Primary outcomes")
      expect(response.body).to include("Preferred")

      get organization_teams_path(organization, view: "clarity_grouped")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Library-focused with team listed")
      expect(response.body).to include("Clarity Library")
      expect(response.body).to include("linked")
    end

    it "renders goals past, present, and future without changing the default view" do
      team
      hit = create(:goal, creator: teammate, owner: team, title: "Lifecycle commit hit", started_at: 3.weeks.ago, completed_at: 2.days.ago, initial_confidence: "commit", privacy_level: "everyone_in_company", goal_type: "qualitative_key_result", most_likely_target_date: 1.week.from_now)
      create(:goal_check_in, goal: hit, confidence_percentage: 100)
      present = create(:goal, creator: teammate, owner: team, title: "Lifecycle present", started_at: 1.week.ago, privacy_level: "everyone_in_company", goal_type: "qualitative_key_result")
      create(:goal_check_in, goal: present, confidence_percentage: 70)
      create(:goal, creator: teammate, owner: team, title: "Lifecycle draft", started_at: nil, privacy_level: "everyone_in_company", goal_type: "qualitative_key_result")
      create(:goal, creator: teammate, owner: team, title: "Lifecycle scheduled", started_at: 2.weeks.from_now, privacy_level: "everyone_in_company", goal_type: "qualitative_key_result")
      hidden_creator = create(:teammate, organization: organization, first_employed_at: 1.year.ago)
      create(:goal, creator: hidden_creator, owner: team, title: "Hidden lifecycle draft", started_at: nil, privacy_level: "only_creator", goal_type: "qualitative_key_result")

      get organization_teams_path(organization)
      expect(response.body).to include("Goals past, present, and future")
      expect(response.body).to include("Started Team Goals")
      expect(response.body).not_to include(">Past (90 days)<")

      get organization_teams_path(organization, view: "goals_lifecycle_grouped")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Goals past, present, and future")
      expect(response.body).to include(">Past (90 days)<")
      expect(response.body).to include(">Present<")
      expect(response.body).to include(">Future<")
      expect(response.body).to include("Commit")
      expect(response.body).to include("1 hit")
      expect(response.body).not_to include("1 done")
      expect(response.body).not_to include("Unset")
      expect(response.body).to include("avg 70%")
      expect(response.body).to include("1 draft")
      expect(response.body).to include("1 scheduled")
      expect(response.body).to include("Next start")
      expect(response.body).not_to include("Lifecycle commit hit")
      expect(response.body).not_to include("Hidden lifecycle draft")
      expect(response.body).to include("teamsListPageHelp")
      expect(response.body).to include("Customize View")
    end

    it "links each listed team goal title" do
      team
      goal = create(:goal, creator: teammate, owner: team, title: "Cut cycle time", started_at: 1.week.ago, privacy_level: "everyone_in_company")
      get organization_teams_path(organization, view: "goals_titles_grouped")
      expect(response).to have_http_status(:success)
      expect(response.body).to include(organization_goal_path(organization, goal))
      expect(response.body).to include("Cut cycle time")
      expect(response.body).to include("Started Team Goals")
    end

    it "renders nested Quick View with a selected team preview" do
      parent = create(:department, company: organization, name: "QV Parent")
      child = create(:department, company: organization, name: "QV Child", parent_department: parent)
      nested_team = create(:team, company: organization, name: "QV Nested Team", department: child)
      create(:team_member, team: nested_team, company_teammate: teammate)
      goal = create(:goal, creator: teammate, owner: nested_team, title: "QV team goal", started_at: 1.week.ago, privacy_level: "everyone_in_company")

      get organization_teams_path(organization, view: "quick_view")
      expect(response).to have_http_status(:success)
      expect(assigns(:view_style)).to eq("quick_view")
      expect(response.body).to include("teams-quick-view-layout")
      expect(response.body).to include("quick-view-folder")
      expect(response.body).to include("QV Parent")
      expect(response.body).to include("QV Child")
      expect(response.body).to include("QV Nested Team")
      expect(response.body).to include(quick_view_organization_team_path(organization, nested_team))
      expect(response.body).to include("Select a team to preview it here.")
      expect(response.body).not_to include(">Started Team Goals<")

      get organization_teams_path(organization, view: "quick_view", team: nested_team.id)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Open full page")
      expect(response.body).to include(organization_team_path(organization, nested_team))
      expect(response.body).to include("QV Child")
      expect(response.body).to include(teammate.person.preferred_first_then_last_display_name)
      expect(response.body).to include("QV team goal")
      expect(response.body).to include(organization_goal_path(organization, goal))
      expect(response.body).to include("is-selected")

      get quick_view_organization_team_path(organization, nested_team),
          headers: { "Turbo-Frame" => "teams_quick_view" }
      expect(response).to have_http_status(:success)
      expect(response.body).to include("teams_quick_view")
      expect(response.body).to include("QV Nested Team")
      expect(response.body).to include("Open full page")
      expect(response.body).to include("QV team goal")

      get quick_view_organization_team_path(organization, nested_team)
      expect(response).to redirect_to(organization_teams_path(organization, view: "quick_view", team: nested_team.id))
    end

    it "keeps Quick View available on My Teams" do
      other_team = create(:team, company: organization, name: "Other Team")
      create(:team_member, team: team, company_teammate: teammate)

      get organization_teams_path(organization, view: "quick_view", member_of: "me")
      expect(response).to have_http_status(:success)
      expect(response.body).to include("My Teams")
      expect(response.body).to include("teams-quick-view-layout")
      expect(response.body).to include(team.name)
      expect(response.body).not_to include(other_team.name)
      expect(response.body).to include("Just my teams")
    end
  end

  describe "GET /organizations/:organization_id/teams/customize_view" do
    it "returns success and renders the customize form" do
      get customize_view_organization_teams_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Customize Teams View")
      expect(response.body).to include("Just my teams")
      expect(response.body).to include("Leave all unchecked to include every type.")
      expect(response.body).to include("Long-lived")
      expect(response.body).to include("Short-lived")
      expect(response.body).to include("Library co-owners")
      expect(response.body).to include("MAAP Maintainers")
      expect(response.body).to include("Quick View")
      expect(response.body).to include("view_quick_view")
      expect(response.body).to include("Goals-focused with team listed")
      expect(response.body).to include("Goals past, present, and future")
      expect(response.body).to include("Outcomes-focused with team listed")
      expect(response.body).to include("Apply View")
    end
  end

  describe "PATCH /organizations/:organization_id/teams/update_view" do
    it "redirects back to the teams list with the chosen view params" do
      patch update_view_organization_teams_path(organization), params: {
        member_of: "me",
        team_types: "all",
        view: "huddle_grouped",
        sort: "name",
        direction: "desc",
        spotlight: "none"
      }
      expect(response).to redirect_to(
        organization_teams_path(
          organization,
          member_of: "me",
          team_types: "all",
          view: "huddle_grouped",
          sort: "name",
          direction: "desc",
          spotlight: "none"
        )
      )
    end

    it "treats unchecked or fully checked type boxes as all team types" do
      patch update_view_organization_teams_path(organization), params: {
        view: "goals_grouped",
        sort: "name",
        direction: "asc",
        spotlight: "confidence_overview"
      }
      expect(response).to redirect_to(organization_teams_path(organization, team_types: "all", view: "goals_grouped", sort: "name", direction: "asc", spotlight: "confidence_overview"))

      patch update_view_organization_teams_path(organization), params: {
        team_types: Team::TEAM_TYPES,
        view: "goals_grouped",
        sort: "name",
        direction: "asc",
        spotlight: "confidence_overview"
      }
      expect(response).to redirect_to(organization_teams_path(organization, team_types: "all", view: "goals_grouped", sort: "name", direction: "asc", spotlight: "confidence_overview"))
    end

    it "keeps the default operating types without a team_types param" do
      patch update_view_organization_teams_path(organization), params: {
        team_types: %w[long_lived short_lived],
        view: "goals_grouped",
        sort: "name",
        direction: "asc",
        spotlight: "confidence_overview"
      }
      expect(response).to redirect_to(
        organization_teams_path(
          organization,
          view: "goals_grouped",
          sort: "name",
          direction: "asc",
          spotlight: "confidence_overview"
        )
      )
    end

    it "keeps a custom checkbox mix of team types" do
      patch update_view_organization_teams_path(organization), params: {
        team_types: %w[short_lived maap_maintainers],
        view: "goals_grouped",
        sort: "name",
        direction: "asc",
        spotlight: "confidence_overview"
      }
      expect(response).to redirect_to(
        organization_teams_path(
          organization,
          team_types: %w[short_lived maap_maintainers],
          view: "goals_grouped",
          sort: "name",
          direction: "asc",
          spotlight: "confidence_overview"
        )
      )
    end
  end

  describe "GET /organizations/:organization_id/teams/new" do
    it "renders the new team form with duration and administrative types" do
      get new_organization_team_path(organization)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("New Team")
      expect(response.body).to include("Team type")
      expect(response.body).to include("Long-lived")
      expect(response.body).to include("Short-lived")
      expect(response.body).to include("Library co-owners")
      expect(response.body).to include("MAAP Maintainers")
      expect(response.body).to include("Create Team")
    end
  end

  describe 'GET /organizations/:organization_id/teams/:id' do
    it 'displays department when set' do
      dept = create(:department, company: organization, name: 'Engineering')
      team.update!(department: dept)
      get organization_team_path(organization, team)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Department')
      expect(response.body).to include(dept.display_name)
      expect(response.body).to include(organization_department_path(organization, dept))
      # Breadcrumb: Teams → department → team
      teams_crumb_idx = response.body.index(organization_teams_path(organization))
      dept_crumb_idx = response.body.index(organization_department_path(organization, dept))
      expect(teams_crumb_idx).to be_present
      expect(dept_crumb_idx).to be_present
      expect(teams_crumb_idx).to be < dept_crumb_idx
    end

    it 'displays No department when team has no department' do
      get organization_team_path(organization, team)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('No department')
      expect(response.body).not_to include('organization/departments/')
    end

    it 'renders page help, header edit, team switcher, and actions spotlight without team details card' do
      other_team = create(:team, company: organization, name: 'Other Squad')

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('teamShowPageHelp')
      expect(response.body).to include('Edit Team')
      expect(response.body).to include('Switch team')
      expect(response.body).to include(organization_team_path(organization, other_team))
      expect(response.body).to include('Spotlight')
      expect(response.body).to include('Actions')
      expect(response.body).to include(manage_members_organization_team_path(organization, team))
      expect(response.body).to include(manage_primary_outcomes_organization_team_path(organization, team))
      expect(response.body).to include(archive_organization_team_path(organization, team))
      expect(response.body).not_to include('Team Details')
    end

    it 'shows team type, clarity ownership, and MAAP maintainer sections' do
      team.update!(team_type: 'library_co_owners')
      create(:document, :with_text_block, organization: organization, owner: team, title: 'Team Playbook')
      assignment = create(:assignment, company: organization, title: 'Maintained Assignment')
      create(:object_maintainer, maintainable: assignment, maintainer: team)

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Library co-owners')
      expect(response.body).to include('Clarity docs this team owns')
      expect(response.body).to include('Team Playbook')
      expect(response.body).to include(organization_clarity_document_path(organization, Document.find_by!(title: 'Team Playbook')))
      expect(response.body).to include('MAAP objects this team maintains')
      expect(response.body).to include('Maintained Assignment')
    end

    it 'renders a compact react strip below linked unfurled clarity docs' do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: teammate,
                        title: 'Team Escalation',
                        body: 'Call the team lead first.')
      create(:document_link, document: document, linkable: team)

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Team Escalation')
      expect(response.body).to include('Call the team lead first.')
      expect(response.body).to include('bi-hand-thumbs-up')
      expect(response.body).to include('bi-hand-thumbs-down')
      expect(response.body).to include('data-hover-popover')
      expect(response.body).to include('relevant, up-to-date, and trustworthy')
      expect(response.body).to include("clarity-document-reaction-form-#{document.id}")
      expect(response.body.index('Call the team lead first.')).to be < response.body.index("clarity-document-reaction-#{document.id}")
      expect(response.body).to include(organization_clarity_document_reactions_path(organization, document))
    end

    it 'includes prior reaction and freshness context in the compact react popover' do
      document = create(:document, :with_text_block,
                        organization: organization,
                        owner: teammate,
                        title: 'Already Reacted',
                        body: 'Seen this before.',
                        verified_at: 3.days.ago)
      create(:document_link, document: document, linkable: team)
      create(:document_reaction, document: document, company_teammate: teammate,
             helpfulness: 'helpful', trustworthiness: 'fully_trustworthy',
             created_at: 1.day.ago)

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Your last reaction:')
      expect(response.body).to include('Helpful')
      expect(response.body).to include('Trustworthy')
      expect(response.body).to include('Last edited:')
      expect(response.body).to include('Last verified:')
      expect(response.body).to include('text-success')
    end

    it 'collapses member names/emails by default and orders sections as designed' do
      member_person = create(:person, first_name: 'Casey', last_name: 'Member', email: 'casey@example.com')
      member = create(:teammate, person: member_person, organization: organization,
                      first_employed_at: 1.year.ago, last_terminated_at: nil)
      create(:team_member, team: team, company_teammate: member)
      team_goal = create(
        :goal,
        creator: teammate,
        owner: team,
        title: 'Ship the platform rock',
        started_at: 1.week.ago,
        privacy_level: 'everyone_in_company'
      )

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Team Members')
      expect(response.body).to include('Names and emails')
      expect(response.body).to include('id="team-members-directory"')
      expect(response.body).to include('aria-expanded="false"')
      expect(response.body).to match(/class="[^"]*\bcollapse\b/)
      expect(response.body).to include('casey@example.com')
      expect(response.body).to include('Team Goals')
      expect(response.body).to include('Ship the platform rock')
      expect(response.body).to include('confidence-hierarchy')
      expect(response.body).to include('View:')
      expect(response.body).to include('Sort:')
      expect(response.body).to include('goal-sort-direction')
      expect(response.body).to include('Spotlight:')
      expect(response.body).to include('persist=object')
      expect(response.body).to include("confidence-goal-#{team_goal.id}")
      expect(response.body).to include(organization_goal_path(organization, team_goal))
      expect(response.body).to include(organization_goals_path(organization, owner_id: "Team_#{team.id}"))
      expect(response.body).to include(new_organization_goal_path(organization, owner_id: "Team_#{team.id}"))
      members_idx = response.body.index('Team Members')
      names_emails_idx = response.body.index('Names and emails')
      primary_outcomes_idx = response.body.index('Primary Outcomes', names_emails_idx)
      linked_clarity_idx = response.body.index('Above are the Clarity docs linked to this team')
      goals_idx = response.body.index('Team Goals')
      assignments_idx = response.body.index('Team Assignments')
      owned_clarity_idx = response.body.index('Clarity docs this team owns')
      maap_idx = response.body.index('MAAP objects this team maintains')
      asana_idx = response.body.index('Team Asana Link')
      huddle_channel_idx = response.body.index('Huddle Channel')
      kudos_idx = response.body.index('Team Kudos (Last 14 Days)')
      expect(members_idx).to be < names_emails_idx
      expect(names_emails_idx).to be < primary_outcomes_idx
      expect(primary_outcomes_idx).to be < linked_clarity_idx
      expect(linked_clarity_idx).to be < goals_idx
      expect(goals_idx).to be < assignments_idx
      expect(assignments_idx).to be < owned_clarity_idx
      expect(owned_clarity_idx).to be < maap_idx
      expect(maap_idx).to be < asana_idx
      expect(asana_idx).to be < huddle_channel_idx
      expect(huddle_channel_idx).to be < kudos_idx
    end

    it 'nests linked team goals in the confidence hierarchy' do
      parent = create(
        :goal,
        creator: teammate,
        owner: team,
        title: 'Team parent outcome',
        started_at: 1.week.ago,
        privacy_level: 'everyone_in_company'
      )
      child = create(
        :goal,
        creator: teammate,
        owner: team,
        title: 'Team child stone',
        started_at: 1.week.ago,
        privacy_level: 'everyone_in_company'
      )
      create(:goal_link, parent: parent, child: child)

      get organization_team_path(organization, team)

      expect(response).to have_http_status(:success)
      expect(response.body).to include('confidence-hierarchy')
      expect(response.body).to include('font-size: 1.35rem')
      expect(response.body).to include('confidence-hierarchy-node--objective')
      expect(response.body).to include('confidence-hierarchy#toggleChildren')
      expect(response.body).to include('confidence-hierarchy#expandAll')
      expect(response.body).to include('confidence-hierarchy#collapseAll')
      expect(response.body).to include('Expand All')
      expect(response.body).to include('Collapse All')
      expect(response.body).to include("confidence-goal-#{parent.id}")
      expect(response.body).to include("confidence-goal-#{child.id}")
      expect(response.body).to include("confidence-children-#{parent.id}")
      expect(response.body.index("confidence-goal-#{parent.id}")).to be < response.body.index("confidence-goal-#{child.id}")
    end

    it 'persists the embedded goals view preference for this team' do
      create(
        :goal,
        creator: teammate,
        owner: team,
        title: 'Pref team goal',
        started_at: 1.week.ago,
        privacy_level: 'everyone_in_company'
      )

      get organization_team_path(organization, team, view: 'spreadsheet', spotlight: 'none', persist: 'object')
      expect(response).to redirect_to(organization_team_path(organization, team))

      get organization_team_path(organization, team)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('goals-spreadsheet')
      expect(response.body).to include('Pref team goal')
      expect(response.body).to include('Save as default for all goal lists')
    end
  end

  describe 'GET /organizations/:organization_id/teams/:id/manage_members' do
    let(:manage_members_path) { manage_members_organization_team_path(organization, team) }

    let(:member_person) { create(:person, first_name: 'Alex', last_name: 'Member') }
    let!(:member_teammate) do
      create(:teammate, person: member_person, organization: organization,
             first_employed_at: 1.year.ago, last_terminated_at: nil)
    end
    let!(:member_tenure) do
      create(:employment_tenure, company_teammate: member_teammate, company: organization)
    end
    let!(:engineering_department) { create(:department, company: organization, name: 'Engineering') }

    let(:terminated_person) { create(:person, first_name: 'Gone', last_name: 'Former') }
    let!(:terminated_teammate) do
      create(:teammate, person: terminated_person, organization: organization,
             first_employed_at: 6.months.ago, last_terminated_at: 1.month.ago)
    end

    it 'renders the manage members page with selection toolbar UX' do
      get manage_members_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Manage Members')
      expect(response.body).to include('Select Team Members')
      expect(response.body).to include('Search teammates...')
      expect(response.body).to include('data-controller="selection-toolbar options-filter"')
      expect(response.body).to include('None selected')
      expect(response.body).to include('teammate_ids[]')
      assert_select 'input[type="submit"][value="Save Changes"]', count: 2
    end

    it 'shows active teammates with department metadata and excludes terminated' do
      member_tenure.position.title.update!(department: engineering_department)

      get manage_members_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include(member_person.preferred_first_then_last_display_name)
      expect(response.body).to include('Department: Engineering')
      expect(response.body).not_to include(terminated_person.preferred_first_then_last_display_name)
    end
  end

  describe 'PATCH /organizations/:organization_id/teams/:id/update_members' do
    let!(:teammate1) do
      create(:teammate, organization: organization, first_employed_at: 1.year.ago, last_terminated_at: nil)
    end
    let!(:teammate2) do
      create(:teammate, organization: organization, first_employed_at: 1.year.ago, last_terminated_at: nil)
    end

    it 'updates team members and redirects to team show' do
      expect {
        patch update_members_organization_team_path(organization, team), params: {
          teammate_ids: [teammate1.id, teammate2.id]
        }
      }.to change { team.team_members.count }.by(2)

      expect(response).to redirect_to(organization_team_path(organization, team))
    end
  end

  describe 'PATCH /organizations/:organization_id/teams/:id' do
    it 'attaches a profile picture' do
      image = fixture_file_upload('logo.png', 'image/png')
      expect {
        patch organization_team_path(organization, team), params: {
          team: { name: team.name, profile_image: image }
        }
      }.to change { team.reload.profile_image.attached? }.from(false).to(true)
      expect(response).to redirect_to(organization_team_path(organization, team))
    end

    it 'removes a profile picture when remove_profile_image is set' do
      team.profile_image.attach(
        io: StringIO.new(File.binread(Rails.root.join('spec/fixtures/files/logo.png'))),
        filename: 'logo.png',
        content_type: 'image/png'
      )

      patch organization_team_path(organization, team), params: {
        team: { name: team.name, remove_profile_image: '1' }
      }

      expect(response).to redirect_to(organization_team_path(organization, team))
      expect(team.reload.profile_image.attached?).to eq(false)
    end
  end

  describe 'GET /organizations/:id/my_teams' do
    it 'redirects to teams index with member_of=me' do
      get my_teams_organization_path(organization)
      expect(response).to have_http_status(:redirect)
      expect(response.redirect_url).to include("/organizations/#{organization.to_param}/teams")
      expect(response.redirect_url).to include('member_of=me')
    end
  end

  describe 'GET /organizations/:organization_id/teams with member_of=me' do
    it 'shows only teams the current teammate is a member of' do
      other_team = create(:team, company: organization, name: 'Other Team')
      create(:team_member, team: team, company_teammate: teammate)
      get organization_teams_path(organization, member_of: 'me')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('My Teams')
      expect(response.body).to include(team.name)
      expect(response.body).not_to include(other_team.name)
    end

    it 'shows toggle for "Show all Teams" and "Show Just My Teams" when filtered' do
      get organization_teams_path(organization, member_of: 'me')
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Show all Teams')
      expect(response.body).to include('Show Just My Teams')
    end

    it 'still shows every teammate on a filtered team' do
      other_person = create(:person, first_name: 'Riley', last_name: 'Chen')
      other_teammate = create(:teammate, person: other_person, organization: organization,
                             first_employed_at: 1.year.ago, last_terminated_at: nil)
      create(:team_member, team: team, company_teammate: teammate)
      create(:team_member, team: team, company_teammate: other_teammate)

      get organization_teams_path(organization, member_of: 'me')

      expect(response).to have_http_status(:success)
      expect(response.body).to include(team.name)
      expect(response.body).to match(/2\s+members/)
      expect(response.body).to include(other_teammate.person.preferred_first_then_last_display_name)
      expect(response.body).to include(organization_company_teammate_path(organization, other_teammate))
    end
  end
end
