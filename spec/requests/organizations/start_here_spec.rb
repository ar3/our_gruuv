# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Organizations::StartHere', type: :request do
  let(:company) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: company) }

  before do
    teammate
    sign_in_as_teammate_for_request(person, company)
  end

  describe 'GET /organizations/:organization_id/start_here' do
    it 'returns http success' do
      get organization_start_here_path(company)
      expect(response).to have_http_status(:success)
    end

    it 'renders Start Here with title and manager-default widgets' do
      get organization_start_here_path(company)
      expect(response.body).to include('Start Here')
      expect(response.body).to include('quick guide')
      expect(response.body).to include('About')
      expect(response.body).to include('TODOs')
      expect(response.body).to include('Kudos')
      expect(response.body).to include('Insights')
      expect(response.body).to include('start-here-dashboard-skeleton')
    end

    it 'shows the retirement banner with Dec 1 2026 and OG Academy link' do
      get organization_start_here_path(company)
      expect(response.body).to include('This page is retiring on December 1, 2026')
      expect(response.body).to include('reach out to your OG Admin')
      expect(response.body).to include(organization_og_academy_path(company))
      expect(response.body).to include('alert-warning')
    end

    it 'uses org label for get_shit_done when set' do
      create(:company_label_preference, company: company, label_key: 'get_shit_done', label_value: 'Action Items')
      get organization_start_here_path(company)
      expect(response.body).to include('Action Items')
    end

    it 'includes on-page layout controls' do
      get organization_start_here_path(company)
      expect(response.body).to include('Manager default')
      expect(response.body).to include('Manage what widgets appear')
    end

    it 'places the retirement banner after the customize section' do
      get organization_start_here_path(company)
      body = response.body
      expect(body.index('This page is retiring on December 1, 2026')).to be > body.index('Other ways to customize OurGruuv')
    end

    it 'shows Other ways to customize section with navigation and digest info alert' do
      get organization_start_here_path(company)
      expect(response.body).to include('Other ways to customize OurGruuv')
      expect(response.body).to include('Vertical nav behavior')
      expect(response.body).to include('Lock the vertical nav bar open')
      expect(response.body).to include('Keep the vertical nav bar closed unless I open it')
      expect(response.body).to include('Notification timing and delivery preferences moved to the Notifications tab on your profile.')
      expect(response.body).to include('Open notification settings')
    end

    it 'shows start page picker' do
      get organization_start_here_path(company)
      expect(response.body).to include('Start page when I open')
      expect(response.body).to include('id="start_here_start_page"')
    end
  end

  describe 'POST /organizations/:organization_id/start_here/widget_dashboards' do
    before { get organization_start_here_path(company) }

    it 'returns JSON with html for widgets on the user dashboard' do
      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[about_me get_shit_done] },
           as: :json
      expect(response).to have_http_status(:success)
      json = JSON.parse(response.body)
      expect(json['widgets']['about_me']['ok']).to eq(true)
      expect(json['widgets']['about_me']['html']).to be_present
      expect(json['widgets']['about_me']['html']).to include('Your clarity check-ins, goal confidence checks, observations, and growth in one place.')
      expect(json['widgets']['get_shit_done']['ok']).to eq(true)
    end

    it 'returns check-in status widget html with action-slot % clear' do
      post organization_start_here_add_widget_path(company), params: { widget_id: "my_check_in" }
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: "item",
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: "Position",
        entity_id: 1,
        status: EngagementHealth::HEALTHY,
        inputs: { "name" => "Engineer" },
        computed_at: Time.current
      )

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[my_check_in] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "my_check_in", "html").to_s
      expect(json.dig("widgets", "my_check_in", "ok")).to eq(true)
      expect(html).to include("% clear")
      expect(html).to include("clarity-action-slots-summary")
    end

    it 'returns beta_check_in_history card body with same check-in clarity partial' do
      post organization_start_here_add_widget_path(company), params: { widget_id: "beta_check_in_history" }
      EngagementHealthStatus.create!(
        teammate: teammate,
        organization: company,
        level: "item",
        category: EngagementHealth::CATEGORY_REQUIRED_CLARITY,
        entity_type: "Position",
        entity_id: 1,
        status: EngagementHealth::HEALTHY,
        inputs: { "name" => "Engineer" },
        computed_at: Time.current
      )

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[beta_check_in_history] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "beta_check_in_history", "html").to_s
      expect(json.dig("widgets", "beta_check_in_history", "ok")).to eq(true)
      expect(html).to include("% clear")
    end

    it 'returns active job view widget with active assignment count and total energy %' do
      post organization_start_here_add_widget_path(company), params: { widget_id: "about_complete_picture" }
      a1 = create(:assignment, company: company)
      create(:assignment_tenure, teammate: teammate, assignment: a1, anticipated_energy_percentage: 25)
      a2 = create(:assignment, company: company)
      create(:assignment_tenure, teammate: teammate, assignment: a2, anticipated_energy_percentage: 35)

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[about_complete_picture] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "about_complete_picture", "html").to_s
      expect(json.dig("widgets", "about_complete_picture", "ok")).to eq(true)
      expect(html).to include("2 active assignments")
      expect(html).to include("60%")
      expect(html).to include("of your energy allocated")
    end

    it 'returns goals health widget with compact spotlight metrics' do
      teammate.update!(first_employed_at: 1.month.ago, last_terminated_at: nil)
      post organization_start_here_add_widget_path(company), params: { widget_id: "insights_goals_health" }

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[insights_goals_health] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "insights_goals_health", "html").to_s
      expect(json.dig("widgets", "insights_goals_health", "ok")).to eq(true)
      expect(html).to include("Total Active Employees")
      expect(html).to include("Healthy")
      expect(html).to include("Warning")
      expect(html).to include("Needs Attention")
      expect(html).to include("goals-health-spotlight-compact")
    end

    it 'returns observations health widget with compact spotlight metrics' do
      teammate.update!(first_employed_at: 1.month.ago, last_terminated_at: nil)
      post organization_start_here_add_widget_path(company), params: { widget_id: "insights_observations_health" }

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[insights_observations_health] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "insights_observations_health", "html").to_s
      expect(json.dig("widgets", "insights_observations_health", "ok")).to eq(true)
      expect(html).to include("Total Active Employees")
      expect(html).to include("Healthy")
      expect(html).to include("Warning")
      expect(html).to include("Needs Attention")
      expect(html).to include("observations-health-spotlight-compact")
    end

    it 'returns check-ins health widget with compact spotlight metrics' do
      teammate.update!(first_employed_at: 1.month.ago, last_terminated_at: nil)
      post organization_start_here_add_widget_path(company), params: { widget_id: "insights_check_ins_health" }

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[insights_check_ins_health] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "insights_check_ins_health", "html").to_s
      expect(json.dig("widgets", "insights_check_ins_health", "ok")).to eq(true)
      expect(html).to include("Total Active Employees")
      expect(html).to include("Healthy")
      expect(html).to include("Warning")
      expect(html).to include("Needs Attention")
      expect(html).to include("check-ins-health-spotlight-compact")
    end

    it 'returns 1:1 hub widget with top priority and green vs attention counts' do
      teammate.update!(first_employed_at: 1.month.ago, last_terminated_at: nil)
      create(:one_on_one_link, teammate: teammate)
      post organization_start_here_add_widget_path(company), params: { widget_id: "one_on_one_hub" }

      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[one_on_one_hub] },
           as: :json
      json = JSON.parse(response.body)
      html = json.dig("widgets", "one_on_one_hub", "html").to_s
      expect(json.dig("widgets", "one_on_one_hub", "ok")).to eq(true)
      expect(html).to include("one-on-one-hub-start-here-compact")
      expect(html).to match(/green|need attention|\(\d+ total\)/)
    end

    it 'omits widget ids that are not on the user dashboard' do
      post organization_start_here_widget_dashboards_path(company),
           params: { widget_ids: %w[about_me not_on_my_dashboard_xyz] },
           as: :json
      json = JSON.parse(response.body)
      expect(json['widgets'].keys).to eq([ 'about_me' ])
    end
  end

  describe 'POST /organizations/:organization_id/start_here/update_start_page' do
    it 'updates start page and redirects' do
      post organization_start_here_update_start_page_path(company), params: { start_page: 'insights' }
      expect(response).to redirect_to(organization_start_here_path(company))
      key = "start_page_#{company.id}"
      expect(UserPreference.for_person(person).reload.preference(key)).to eq('insights')
    end

    it 'accepts clarity check-in hub as start page' do
      post organization_start_here_update_start_page_path(company), params: { start_page: 'clarity_check_in_hub' }
      expect(response).to redirect_to(organization_start_here_path(company))
      key = "start_page_#{company.id}"
      expect(UserPreference.for_person(person).reload.preference(key)).to eq('clarity_check_in_hub')
    end

    it 'rejects invalid start page value' do
      post organization_start_here_update_start_page_path(company), params: { start_page: 'not_a_real_page' }
      expect(response).to redirect_to(organization_start_here_path(company))
      expect(flash[:alert]).to match(/Invalid start page/)
    end
  end

  describe 'POST /organizations/:organization_id/start_here/update_vertical_nav_mode' do
    it 'updates nav mode and syncs open/locked for closed_unless_opened' do
      post organization_start_here_update_vertical_nav_mode_path(company), params: { mode: 'closed_unless_opened' }

      expect(response).to redirect_to(organization_start_here_path(company))
      prefs = UserPreference.for_person(person).reload
      expect(prefs.vertical_nav_mode).to eq('closed_unless_opened')
      expect(prefs.vertical_nav_locked?).to eq(false)
      expect(prefs.vertical_nav_open?).to eq(false)
    end

    it 'rejects invalid vertical nav mode value' do
      post organization_start_here_update_vertical_nav_mode_path(company), params: { mode: 'bad_mode' }
      expect(response).to redirect_to(organization_start_here_path(company))
      expect(flash[:alert]).to match(/Invalid vertical navigation behavior/)
    end
  end

  describe 'POST /organizations/:organization_id/start_here/update_nav_layout' do
    it 'updates nav layout to content_first' do
      post organization_start_here_update_nav_layout_path(company), params: { nav_layout: 'content_first' }

      expect(response).to redirect_to(organization_start_here_path(company))
      expect(UserPreference.for_person(person).reload.nav_layout).to eq('content_first')
    end

    it 'rejects invalid nav layout' do
      post organization_start_here_update_nav_layout_path(company), params: { nav_layout: 'spaceship' }
      expect(response).to redirect_to(organization_start_here_path(company))
      expect(flash[:alert]).to match(/Invalid navigation layout/)
    end
  end

  describe 'Start Here customize radios' do
    it 'shows navigation layout options' do
      get organization_start_here_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Navigation layout')
      expect(response.body).to include('Content-first layout')
      expect(response.body).to include('Icon-only layout')
      expect(response.body).to include('Default vertical layout')
    end
  end

  describe 'POST /organizations/:organization_id/start_here/remove_widget' do
    it 'removes a widget and redirects' do
      post organization_start_here_remove_widget_path(company), params: { widget_id: 'get_shit_done' }
      expect(response).to redirect_to(organization_start_here_path(company))
    end

    it 'redirects to OG Academy when return_to is og_academy' do
      post organization_start_here_remove_widget_path(company),
           params: { widget_id: 'get_shit_done', return_to: 'og_academy' }
      expect(response).to redirect_to(organization_og_academy_path(company))
    end
  end

  describe 'POST /organizations/:organization_id/start_here/add_widget' do
    it 'accepts add for a valid widget id' do
      post organization_start_here_remove_widget_path(company), params: { widget_id: 'get_shit_done' }
      post organization_start_here_add_widget_path(company), params: { widget_id: 'get_shit_done' }
      expect(response).to redirect_to(organization_start_here_path(company))
    end

    it 'redirects to OG Academy when return_to is og_academy' do
      post organization_start_here_remove_widget_path(company), params: { widget_id: 'get_shit_done' }
      post organization_start_here_add_widget_path(company),
           params: { widget_id: 'get_shit_done', return_to: 'og_academy' }
      expect(response).to redirect_to(organization_og_academy_path(company))
    end
  end

  describe 'POST /organizations/:organization_id/start_here/reorder_widget' do
    it 'redirects after reorder' do
      post organization_start_here_reorder_widget_path(company), params: { widget_id: 'about_me', position: 2 }
      expect(response).to redirect_to(organization_start_here_path(company))
    end
  end

  describe 'POST /organizations/:organization_id/start_here/apply_preset' do
    it 'applies non_manager preset' do
      post organization_start_here_apply_preset_path(company), params: { preset: 'non_manager' }
      expect(response).to redirect_to(organization_start_here_path(company))
    end
  end
end
