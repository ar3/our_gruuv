require 'rails_helper'

RSpec.describe 'Company teammate My Growth', type: :request do
  let(:organization) { create(:organization) }
  let(:other_organization) { create(:organization) }
  let(:manager) { create(:person) }
  let(:manager_teammate) { create(:teammate, person: manager, organization: organization) }
  let(:employee) { create(:person) }
  let(:employee_teammate) { create(:teammate, person: employee, organization: organization) }
  let(:peer) { create(:person) }
  let(:peer_teammate) { create(:teammate, person: peer, organization: organization) }

  before do
    create(:employment_tenure, teammate: manager_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: employee_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: peer_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    manager_teammate.update!(first_employed_at: 1.year.ago)
    employee_teammate.update!(first_employed_at: 1.year.ago)
    peer_teammate.update!(first_employed_at: 1.year.ago)
  end

  describe 'authorization' do
    context 'when manager views direct report' do
      before do
        employee_teammate.employment_tenures.active.first&.update!(manager_teammate: manager_teammate)
        sign_in_as_teammate_for_request(manager, organization)
      end

      it 'allows GET my_growth/whole_person' do
        create(:prompt_template, :available, company: organization)
        get my_growth_whole_person_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Growth')
        expect(response.body).to include('context-callout')
        expect(response.body).to include('Begin with the end')
        expect(response.body).to include('Whole person')
        expect(response.body).to include('Grow by experiences')
      end

      it 'hides the Whole person Grow tab when the company has no available prompt templates' do
        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).not_to include(
          my_growth_whole_person_organization_company_teammate_path(organization, employee_teammate)
        )
      end

      it 'shows the Whole person Grow tab when the company has available prompt templates' do
        create(:prompt_template, :available, company: organization)
        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include(
          my_growth_whole_person_organization_company_teammate_path(organization, employee_teammate)
        )
      end

      it 'allows GET my_growth/experiences' do
        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Growth')
        expect(response.body).to include('context-callout')
        expect(response.body).to include('There are four ways to grow')
        expect(response.body).to include('Grow by experiences')
      end

      context 'Grow by experiences energy summary' do
        let(:assignment_one) { create(:assignment, company: organization, title: 'Delivery Lead') }
        let(:assignment_two) { create(:assignment, company: organization, title: 'Team Coach') }

        before do
          create(
            :assignment_tenure,
            teammate: employee_teammate,
            assignment: assignment_one,
            anticipated_energy_percentage: 60,
            ended_at: nil
          )
          create(
            :assignment_tenure,
            teammate: employee_teammate,
            assignment: assignment_two,
            anticipated_energy_percentage: 40,
            ended_at: nil
          )
        end

        it 'links each active assignment card to its check-in page through the title only' do
          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

          expect(response).to have_http_status(:success)
          expect(response.body).not_to include('Check-in & evidence')
          expect(response.body).to include('my-growth-title-link')
          expect(response.body).to include(organization_teammate_assignment_path(organization, employee_teammate, assignment_one))
        end

        it 'shows success summary and chart containers at 100% energy' do
          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('alert-success')
          expect(response.body).to include('add up to 100%')
          expect(response.body).to include('my-growth-experiences-energy-pie-chart')
          expect(response.body).to include('my-growth-experiences-rating-pie-chart')
          expect(response.body).to include('my-growth-experiences-inflight-rating-pie-chart')
          expect(response.body).to include('Energy allocation (official)')
          expect(response.body).to include('Ratings (official)')
          expect(response.body).to include('Energy allocation (in-flight)')
          expect(response.body).to include('Ratings (in-flight)')
          expect(response.body).to include('my-growth-experiences-inflight-energy-pie-chart')
          expect(response.body).to include('Delivery Lead')
          expect(response.body).to include('Team Coach')
        end

        it 'includes manager-completed open ratings in the in-flight rating pie' do
          create(
            :assignment_check_in,
            teammate: employee_teammate,
            assignment: assignment_one,
            employee_completed_at: nil,
            manager_completed_at: Time.current,
            manager_completed_by_teammate: manager_teammate,
            manager_rating: 'working_to_meet',
            official_check_in_completed_at: nil
          )

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('Ratings (in-flight)')
          expect(response.body).to include('my-growth-experiences-inflight-rating-pie-chart')
        end

        it 'shows warning summary and bypass link when energy is 95%' do
          employee_teammate.assignment_tenures.active.find_by(assignment: assignment_two)
            .update!(anticipated_energy_percentage: 35)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('alert-warning')
          expect(response.body).to include('add up to 95%')
          expect(response.body).to include('assignment_tenure_check_in_bypass')
        end

        it 'shows danger summary when energy is 50%' do
          employee_teammate.assignment_tenures.active.find_by(assignment: assignment_one)
            .update!(anticipated_energy_percentage: 30)
          employee_teammate.assignment_tenures.active.find_by(assignment: assignment_two)
            .update!(anticipated_energy_percentage: 20)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('alert-danger')
          expect(response.body).to include('add up to 50%')
        end

        it 'includes rating bucket labels when check-ins exist' do
          create(
            :assignment_check_in,
            :officially_completed,
            teammate: employee_teammate,
            assignment: assignment_one,
            official_rating: 'meeting'
          )

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('Meeting expectations')
          expect(response.body).to include('No finalized check-in')
        end
      end

      it 'offers show/hide suggested assignments with query param and anchor id' do
        et = employee_teammate.employment_tenures.active.first
        position = et.position
        assignment_required = create(:assignment, company: organization, title: 'Required Active Row')
        assignment_suggested = create(:assignment, company: organization, title: 'Suggested Only Row')
        create(:position_assignment, position: position, assignment: assignment_required, assignment_type: 'required')
        create(:position_assignment, :suggested, position: position, assignment: assignment_suggested)
        create(:assignment_tenure, teammate: employee_teammate, assignment: assignment_required)

        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
        expect(response.body).to include('Show suggested assignments')
        expect(response.body).to include('show_suggested=true')
        expect(response.body).to include('suggested-assignments-toggle')

        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate, show_suggested: true)
        expect(response.body).to include('Hide suggested assignments')
        expect(response.body).to include('Suggested Only Row')
      end

      context 'Grow by experiences assignment cards' do
        let(:assignment) { create(:assignment, company: organization, title: 'North Star Delivery') }
        let(:base_goal_attrs) do
          {
            company_id: organization.id,
            creator: manager_teammate,
            owner: employee_teammate,
            goal_type: 'inspirational_objective',
            most_likely_target_date: nil,
            earliest_target_date: nil,
            latest_target_date: nil,
            completed_at: nil,
            deleted_at: nil
          }
        end
        let(:started_goal_attrs) { base_goal_attrs.merge(started_at: 1.day.ago) }
        let(:draft_goal_attrs) { base_goal_attrs.merge(started_at: nil) }

        before do
          employee.update!(first_name: 'Jamie', last_name: 'Rivera')
          create(:assignment_tenure, teammate: employee_teammate, assignment: assignment)
        end

        it 'shows set-goal link when there is no incomplete unarchived goal for that assignment and teammate' do
          casual = employee_teammate.reload.person.casual_name
          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Set goal for #{casual} &amp; #{assignment.title}")
          expect(response.body).to include("/assignments/#{assignment.to_param}/choose_manage_goals")
          expect(response.body).to include("for_company_teammate_id=#{employee_teammate.id}")
        end

        it 'includes OGO deep link with observee and assignment rateable' do
          casual = employee_teammate.reload.person.casual_name
          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include('/observations/new')
          expect(response.body).to include("observee_ids%5B%5D=#{employee_teammate.id}")
          expect(response.body).to include('rateable_type=Assignment')
          expect(response.body).to include("rateable_id=#{assignment.id}")
          expect(response.body).to include("Add a win/challenge/note (OGO) about #{casual} &amp; #{assignment.title}")
        end

        it 'preserves show_suggested in return_url for OGO and goal links when present' do
          get my_growth_experiences_organization_company_teammate_path(
            organization,
            employee_teammate,
            show_suggested: true
          )
          expect(response.body).to include('show_suggested%3Dtrue')
        end

        it 'shows add-to-goals when an associated goal is started (incomplete and unarchived)' do
          casual = employee_teammate.reload.person.casual_name
          goal = create(:goal, **started_goal_attrs)
          create(:goal_association, goal: goal, associable: assignment)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Add to the 1 active goal for #{casual} &amp; #{assignment.title}")
        end

        it 'shows add-to-goals when an associated goal is still a draft (incomplete and unarchived)' do
          casual = employee_teammate.reload.person.casual_name
          goal = create(:goal, **draft_goal_attrs)
          create(:goal_association, goal: goal, associable: assignment)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Add to the 1 active goal for #{casual} &amp; #{assignment.title}")
        end

        it 'still shows set-goal when the only associated goals are completed' do
          casual = employee_teammate.reload.person.casual_name
          g = create(:goal, **started_goal_attrs.merge(completed_at: 1.day.ago))
          create(:goal_association, goal: g, associable: assignment)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Set goal for #{casual} &amp; #{assignment.title}")
        end

        it 'still shows set-goal when the only associated goals are archived (soft-deleted)' do
          casual = employee_teammate.reload.person.casual_name
          g = create(:goal, **started_goal_attrs.merge(deleted_at: 1.day.ago))
          create(:goal_association, goal: g, associable: assignment)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Set goal for #{casual} &amp; #{assignment.title}")
        end

        it 'counts only open goals when mixing completed and open associations' do
          casual = employee_teammate.reload.person.casual_name
          open_g = create(:goal, **started_goal_attrs.merge(title: 'Open'))
          done_g = create(:goal, **started_goal_attrs.merge(title: 'Done', completed_at: 1.day.ago))
          create(:goal_association, goal: open_g, associable: assignment)
          create(:goal_association, goal: done_g, associable: assignment)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Add to the 1 active goal for #{casual} &amp; #{assignment.title}")
        end

        it 'pluralizes when multiple incomplete unarchived goals are associated' do
          casual = employee_teammate.reload.person.casual_name
          g1 = create(:goal, **started_goal_attrs.merge(title: 'First linked goal'))
          g2 = create(:goal, **started_goal_attrs.merge(title: 'Second linked goal'))
          create(:goal_association, goal: g1, associable: assignment)
          create(:goal_association, goal: g2, associable: assignment)

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include("Add to the 2 active goals for #{casual} &amp; #{assignment.title}")
        end

        it 'includes a goals popover with confidence and saved-at details when open goals exist' do
          goal = create(:goal, **started_goal_attrs.merge(title: 'Ship onboarding'))
          create(:goal_association, goal: goal, associable: assignment)
          check_in = create(
            :goal_check_in,
            goal: goal,
            confidence_percentage: 75,
            confidence_reporter: employee,
            check_in_week_start: Date.current.beginning_of_week(:monday)
          )
          check_in.update_columns(created_at: Time.zone.parse('2026-03-12 10:00'))

          get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include('data-bs-toggle="popover"')
          expect(response.body).to include('Ship onboarding')
          expect(response.body).to include('75% as of')
          expect(response.body).to include("to see all of the goals, click on the #{assignment.title} name link above")
        end
      end

      it 'allows GET my_growth/abilities' do
        get my_growth_abilities_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('context-callout')
        expect(response.body).to include('There are four ways to grow')
        expect(response.body).to include('Grow by Abilities')
        expect(response.body).to include('my-growth-abilities-pre-calibration-banner')
        expect(response.body).to include('important space in')
        expect(response.body).to include("<strong>#{employee.casual_name}&#39;s</strong>")
        expect(response.body).to include('The Abilities listed below')
        expect(response.body).to include('qualified for specific Assignments')
        expect(response.body).to include('my-growth-abilities-pre-calibration-cta')
        expect(response.body).to include(
          "But First... Let's calibrate what Abilities you've demonstrated at #{organization.display_name} thus far."
        )
        expect(response.body).to include(ability_milestone_calibration_organization_company_teammate_path(organization, employee_teammate))
        expect(response.body).to include(manager.casual_name)
        expect(response.body).to include('will disappear after the first calibration is complete')
      end

      context 'Grow by abilities grid' do
        let(:title) { create(:title, company: organization) }
        let(:position_level) { create(:position_level, position_major_level: title.position_major_level) }
        let(:current_position) { create(:position, title: title, position_level: position_level) }
        let(:target_title) { create(:title, company: organization) }
        let(:target_position_level) { create(:position_level, position_major_level: target_title.position_major_level) }
        let(:target_position) { create(:position, title: target_title, position_level: target_position_level) }
        let(:ability_direct) { create(:ability, company: organization, name: 'DirectAbility') }
        let(:ability_from_assignment) { create(:ability, company: organization, name: 'AssignAbility') }
        let(:assignment) { create(:assignment, company: organization, title: 'Req Assign Title') }

        before do
          employee_teammate.employment_tenures.active.first.update!(position: current_position)
          create(:position_ability, position: current_position, ability: ability_direct, milestone_level: 2)
          create(:assignment_ability, assignment: assignment, ability: ability_from_assignment, milestone_level: 3)
          create(:position_assignment, position: current_position, assignment: assignment, assignment_type: 'required')
          create(:teammate_milestone, company_teammate: employee_teammate, ability: ability_from_assignment, milestone_level: 1)
          employee_teammate.update!(next_goal_position: target_position)
          create(:position_ability, position: target_position, ability: ability_direct, milestone_level: 3)
        end

        it 'renders ability rows with Direct and assignment captions, teammate links, mileage section, and miles popovers' do
          casual = employee.reload.casual_name
          get my_growth_abilities_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include('my-growth-experience-day-to-day-stack')
          expect(response.body).to include("Add a win/challenge/note (OGO) about #{casual} &amp; DirectAbility")
          expect(response.body).to include('rateable_type=Ability')
          expect(response.body).to include("rateable_id=#{ability_direct.id}")
          expect(response.body).to include('choose_manage_goals')
          expect(response.body).to include('DirectAbility')
          expect(response.body).to include('AssignAbility')
          expect(response.body).to include('Direct requires M2')
          expect(response.body).to include('requires M3')
          expect(response.body).to include('Req Assign Title')
          expect(response.body).to include(organization_teammate_assignment_path(organization, employee_teammate, assignment))
          expect(response.body).to include(organization_teammate_ability_path(organization, employee_teammate, ability_direct))
          expect(response.body).to include('my-growth-ability-miles')
          expect(response.body).to include('data-bs-toggle="popover"')
          expect(response.body).to include('Miles are a way to allow people to go after expertise')
          expect(response.body).to include('border-warning')
          expect(response.body).to include("Need M2 for current")
          expect(response.body).not_to include("for #{current_position.display_name}")
          expect(response.body).to include("my-growth-title-link")
          expect(response.body).to include("my-growth-destination-link")
          expect(response.body).to include("DirectAbility + #{employee.max_two_initials.upcase}")
          expect(response.body).to include("Prepare to award")
          expect(response.body).to include("teammate_id=#{employee_teammate.id}")
          expect(response.body).to include("ability_id=#{ability_direct.id}")
          expect(response.body).to include('my-growth-abilities-mileage-totals-rule')
          expect(response.body).to include('Miles earned')
          expect(response.body).to include('Miles needed')
          expect(response.body).to include(new_bulk_milestone_award_organization_company_teammate_path(organization, employee_teammate))
          expect(response.body).to include('Prefer the one-time milestone calibration')
          expect(response.body).to include('One-time ability milestone calibration')
          expect(response.body).to include('required Abilities have been calibrated')
          expect(response.body).to include('Abilities still need calibration')
          expect(response.body).not_to include('my-growth-abilities-pre-calibration-banner')
        end

        it 'hides Prepare to award when the teammate views their own Grow by Abilities' do
          sign_in_as_teammate_for_request(employee, organization)

          get my_growth_abilities_organization_company_teammate_path(organization, employee_teammate)

          expect(response).to have_http_status(:success)
          expect(response.body).to include('DirectAbility')
          expect(response.body).not_to include('Prepare to award')
        end

        it 'shows target-threshold pill when current is met but target is not' do
          create(:teammate_milestone, company_teammate: employee_teammate, ability: ability_direct, milestone_level: 2)

          get my_growth_abilities_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include("Need M3 for target")
          expect(response.body).to include('bg-info-subtle')
        end

        it 'shows combined threshold pill when current and target share the same unmet milestone' do
          shared_ability = create(:ability, company: organization, name: 'SharedThresholdAbility')
          create(:position_ability, position: current_position, ability: shared_ability, milestone_level: 4)
          create(:position_ability, position: target_position, ability: shared_ability, milestone_level: 4)

          get my_growth_abilities_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include("Need M4 for current + target")
        end

        it 'shows no-target alert when next goal position is blank' do
          employee_teammate.update!(next_goal_position: nil)
          get my_growth_abilities_organization_company_teammate_path(organization, employee_teammate)
          expect(response.body).to include('does not have a target position')
        end
      end

      it 'allows GET my_growth/goals' do
        get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('context-callout')
        expect(response.body).to include('There are four ways to grow')
        expect(response.body).to include('Grow by Goals')
        expect(response.body).to include('data-controller="in-page-section-nav"')
        expect(response.body).to include('On this page')
        expect(response.body).to include('my-growth-section')
        expect(response.body).to include('id="active-goals"')
        expect(response.body).to include('id="missing-goals"')
        expect(response.body).to include('id="goal-history"')
        expect(response.body).to include('Active Goals')
        expect(response.body).to include('Missing Goals')
        expect(response.body).to include('Goal History')
        expect(response.body).to include('draft + active')
        expect(response.body).to include('Go add confidence checks on')
        expect(response.body).to include('draft goals')
        expect(response.body).to include('Weekly goal confidence check (in bulk)')
        expect(response.body).to include('Working to Meet')
        expect(response.body).to include('Exceed expectation requirement')
        expect(response.body).to include('Missing milestone goals')
        expect(response.body).to include('No active goals')
        expect(response.body).to include('Completed goals')
        expect(response.body).to include('No completed goals in this timeframe yet')

        doc = Nokogiri::HTML(response.body)
        review_link = doc.css('a').find { |a| a.text.include?('Go review') && a.text.include?('draft + active') }
        check_in_link = doc.css('a').find { |a| a.text.include?('Go add confidence checks on') }
        expect(review_link).to be_present
        expect(review_link['href']).not_to include('view=')
        expect(check_in_link).to be_present
        expect(check_in_link['href']).to include('view=hierarchical-collapsible')
      end

      it 'renders Start goal on draft teasers and a remaining-drafts CTA' do
        create(
          :goal,
          creator: employee_teammate,
          owner: employee_teammate,
          company: organization,
          title: 'Draft teaser goal',
          started_at: nil
        )
        3.times do |i|
          create(
            :goal,
            creator: employee_teammate,
            owner: employee_teammate,
            company: organization,
            title: "Extra draft goal #{i}",
            started_at: nil
          )
        end

        get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

        expect(response.body).to include('Start goal')
        expect(response.body).to include('Or start one of the other')
        expect(response.body).to include('draft goal')
      end

      context 'Missing Goals active pills and draft links' do
        let(:position) { employee_teammate.employment_tenures.active.first.position }
        let(:ability) { create(:ability, company: organization, name: 'MilestoneGapAbility') }
        let(:assignment) { create(:assignment, company: organization, title: 'Wtm Covered') }

        before do
          create(:position_ability, position: position, ability: ability, milestone_level: 2)
          create(:assignment_tenure, teammate: employee_teammate, assignment: assignment)
          create(:assignment_check_in, :finalized, :working_to_meet, teammate: employee_teammate, assignment: assignment)
        end

        it 'shows an active-goals popover on WTM and milestone rows' do
          wtm_goal = create(
            :goal,
            owner: employee_teammate,
            creator: employee_teammate,
            company: organization,
            title: 'WTM active goal',
            started_at: 1.week.ago
          )
          create(:goal_association, goal: wtm_goal, associable: assignment)

          milestone_goal = create(
            :goal,
            owner: employee_teammate,
            creator: employee_teammate,
            company: organization,
            title: 'Milestone active goal',
            started_at: 1.week.ago
          )
          create(:goal_association, goal: milestone_goal, associable: ability)

          get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('1 active goal')
          expect(response.body).to include('data-bs-toggle="popover"')
          expect(response.body).to include('WTM active goal')
          expect(response.body).to include('Milestone active goal')
          expect(response.body).to include("to see all of the goals, click on the #{assignment.title} name link above")
          expect(response.body).to include("to see all of the goals, click on the #{ability.name} name link above")
        end

        it 'links milestone draft goals to the goals index filtered by teammate and draft status' do
          draft_goal = create(
            :goal,
            owner: employee_teammate,
            creator: employee_teammate,
            company: organization,
            title: 'Milestone draft goal',
            started_at: nil
          )
          create(:goal_association, goal: draft_goal, associable: ability)

          get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('1 draft goal')
          expect(response.body).to include("owner_id=CompanyTeammate_#{employee_teammate.id}")
          expect(response.body).to include('status=draft')
        end
      end

      it 'renders goals hub sections with map, confidence, then history charts' do
        create(
          :goal,
          creator: employee_teammate,
          owner: employee_teammate,
          company: organization,
          title: 'Grow network goal',
          started_at: 1.week.ago
        )
        get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)
        body = response.body
        expect(body).to include('Visualize goal map')
        expect(body).to include('Expand to see your 1 goal&#39;s relationships visualized')
        expect(body).to include('goals-network-graph')
        expect(body).to include('Organization')
        expect(body).to include('data-goals-network-graph-target="organizationContainer"')
        expect(body).to include('data-goals-network-graph-defer-init-value')
        expect(body).to include('my-growth-goals-network-collapse')
        expect(body).to match(/aria-selected="true"[^>]*class="[^"]*nav-link active[^"]*"[^>]*>\s*Network/m)
        expect(body).not_to include('goals-network-mermaid')
        expect(body).not_to include('mermaid.min.js')

        active_idx = body.index('id="active-goals"')
        map_idx = body.index('id="active-goal-map"')
        confidence_idx = body.index('id="active-confidence"')
        missing_idx = body.index('id="missing-goals"')
        history_idx = body.index('id="goal-history"')
        week_idx = body.index('id="goals-by-week"')
        expect(active_idx).to be_present
        expect(map_idx).to be_present
        expect(confidence_idx).to be_present
        expect(missing_idx).to be_present
        expect(history_idx).to be_present
        expect(week_idx).to be_present
        expect(body).to include('Weekly goal confidence check (in bulk)')
        expect(active_idx).to be < map_idx
        expect(map_idx).to be < confidence_idx
        expect(confidence_idx).to be < missing_idx
        expect(missing_idx).to be < history_idx
        expect(history_idx).to be < week_idx
      end

      context 'completed goals journey' do
        let!(:hit_goal) do
          goal = create(
            :goal,
            creator: employee_teammate,
            owner: employee_teammate,
            company: organization,
            title: 'Ship the launch',
            started_at: 3.weeks.ago,
            completed_at: 5.days.ago,
            most_likely_target_date: Date.current + 1.week
          )
          create(
            :goal_check_in,
            goal: goal,
            confidence_reporter: employee,
            check_in_week_start: 5.days.ago.to_date.beginning_of_week(:monday),
            confidence_percentage: 100,
            confidence_reason: 'Launched with the team'
          )
          goal
        end

        let!(:learning_goal) do
          goal = create(
            :goal,
            creator: employee_teammate,
            owner: employee_teammate,
            company: organization,
            title: 'Try the stretch bet',
            started_at: 4.weeks.ago,
            completed_at: 2.days.ago,
            most_likely_target_date: Date.current + 1.week
          )
          create(
            :goal_check_in,
            goal: goal,
            confidence_reporter: employee,
            check_in_week_start: 2.days.ago.to_date.beginning_of_week(:monday),
            confidence_percentage: 0,
            confidence_reason: 'Learned what not to do next time'
          )
          goal
        end

        it 'shows the milestone chart and celebratory list rows' do
          get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('Completed goals')
          expect(response.body).to include('my-growth-completed-goals-path-chart')
          expect(response.body).to include('Ship the launch')
          expect(response.body).to include('Try the stretch bet')
          expect(response.body).to include('>Hit<')
          expect(response.body).to include('>Learning<')
          expect(response.body).to include('Learned what not to do next time')
          expect(response.body).not_to include('>Missed<')
          expect(response.body).to include(organization_goal_path(organization, hit_goal))
          expect(response.body).to include(organization_goal_path(organization, learning_goal))
          expect(response.body).to include('id="completed-goals"')
          expect(response.body).to include('Goal History')
          expect(response.body).to include('Last 90 days')
          expect(response.body).to include('#goal-history')
        end
      end

      context 'bulk confidence check section' do
        let!(:active_goal) do
          create(:goal,
            creator: employee_teammate,
            owner: employee_teammate,
            company: organization,
            started_at: 1.week.ago,
            most_likely_target_date: 1.month.from_now,
            title: 'Bulk check-in goal')
        end

        it 'renders bulk check-in fields for active goals' do
          get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('Bulk check-in goal')
          expect(response.body).to include("goal_check_ins[#{active_goal.id}][confidence_percentage]")
          expect(response.body).to include(bulk_update_check_ins_organization_goals_path(organization))
          expect(response.body).to include('Save all confidence checks')
        end

        it 'saves bulk check-ins and returns to grow by goals' do
          sign_in_as_teammate_for_request(employee, organization)
          return_url = my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

          post bulk_update_check_ins_organization_goals_path(organization),
               params: {
                 return_url: return_url,
                 goal_check_ins: {
                   active_goal.id => {
                     confidence_percentage: '80',
                     confidence_reason: 'On track'
                   }
                 }
               }

          expect(response).to redirect_to(return_url)
          follow_redirect!
          expect(response.body).to include('Successfully saved 1 confidence check')

          check_in = GoalCheckIn.find_by(goal: active_goal)
          expect(check_in.confidence_percentage).to eq(80)
          expect(check_in.confidence_reason).to eq('On track')
        end

        it 'shows note/win CTA for manager when goal is creator-owner only check-in' do
          active_goal.update!(edit_check_in_permission: 'only_creator_and_owner')

          get my_growth_goals_organization_company_teammate_path(organization, employee_teammate)

          expect(response.body).to include('Add a note/win/challenge about this goal')
          expect(response.body).not_to include("goal_check_ins[#{active_goal.id}][confidence_percentage]")
        end
      end

      it 'allows GET my_growth/position_change' do
        get my_growth_position_change_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)

        current_position = employee_teammate.employment_tenures.active.first.position
        expect(response.body).to include(organization_position_path(organization, current_position))
        expect(response.body).to include('Current Position')
        expect(response.body).not_to include('Current role')
        expect(response.body).to include('context-callout')
        expect(response.body).to include('There are four ways to grow')
        expect(response.body).to include('Position / Title Change')
      end

      it 'shows Suggested next optgroup for higher same-title levels and outbound path positions' do
        current_position = employee_teammate.employment_tenures.active.first.position
        title = current_position.title
        major = title.position_major_level
        current_major = current_position.position_level.level.to_s.split('.').first.to_i
        higher_level = create(
          :position_level,
          position_major_level: major,
          level: "#{current_major + 1}.1"
        )
        higher_position = create(:position, title: title, position_level: higher_level)

        dest_major = create(:position_major_level, major_level: 8, set_name: "Grow-#{SecureRandom.hex(4)}")
        dest_title = create(:title, company: organization, position_major_level: dest_major, external_title: 'Next Title')
        dest_level = create(:position_level, position_major_level: dest_major, level: '8.1')
        dest_position = create(:position, title: dest_title, position_level: dest_level)
        create(:title_path, from_title: title, to_title: dest_title, path_type: 'natural_progression')

        get my_growth_position_change_organization_company_teammate_path(organization, employee_teammate)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Suggested next (this title)')
        expect(response.body).to include('Suggested next (via title paths)')
        expect(response.body).to include(higher_position.display_name)
        expect(response.body).to include(dest_position.display_name)
      end

      it 'shows a short note when the career map has no suggested next positions' do
        current_position = employee_teammate.employment_tenures.active.first.position
        current_position.title.update!(end_cap: true)

        get my_growth_position_change_organization_company_teammate_path(organization, employee_teammate)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('end-cap')
        expect(response.body).not_to include('Suggested next (this title)')
        expect(response.body).not_to include('Suggested next (via title paths)')
      end

      it 'defaults target position to current and shows keystone conversation section' do
        current_position = employee_teammate.employment_tenures.active.first.position
        employee_teammate.update!(next_goal_position: nil)
        required_assignment = create(:assignment, company: organization, title: 'Keystone Required Assignment')
        create(
          :position_assignment,
          position: current_position,
          assignment: required_assignment,
          assignment_type: 'required'
        )

        get my_growth_position_change_organization_company_teammate_path(organization, employee_teammate)

        expect(response).to have_http_status(:success)
        expect(employee_teammate.reload.next_goal_position_id).to eq(current_position.id)
        expect(response.body).to include('Path to an eligibility conversation')
        expect(response.body).to include('Keystone path')
        expect(response.body).to include('Keystone Required Assignment')
        expect(response.body).to include('Reason a goal is needed')
        expect(response.body).to include('Add goal')
        expect(response.body).to include('No eligibility conversation date yet')
        expect(response.body).to include(choose_manage_goals_organization_assignment_path(organization, required_assignment))
        expect(response.body).to include(organization_teammate_assignment_path(organization, employee_teammate, required_assignment))
      end

      it 'shows derived conversation date when keystone goals cover required gaps' do
        employee_teammate.employment_tenures.active.first&.update!(manager_teammate: manager_teammate)
        current_position = employee_teammate.employment_tenures.active.first.position
        employee_teammate.update!(next_goal_position: current_position)
        required_assignment = create(:assignment, company: organization, title: 'Dated Required Assignment')
        create(
          :position_assignment,
          position: current_position,
          assignment: required_assignment,
          assignment_type: 'required'
        )
        goal = create(
          :goal,
          :active,
          creator: employee_teammate,
          owner: employee_teammate,
          company_id: organization.id,
          title: 'Ship required assignment readiness',
          most_likely_target_date: Date.new(2026, 12, 15)
        )
        create(:goal_association, goal: goal, associable: required_assignment)

        get my_growth_position_change_organization_company_teammate_path(organization, employee_teammate)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Ship required assignment readiness')
        expect(response.body).to include('Active goal')
        expect(response.body).to include(organization_goal_path(organization, goal))
        expect(response.body).to include('should talk about eligibility on')
        expect(response.body).to include('December 15, 2026')
        expect(response.body).to include('does not mean a guaranteed promotion')
      end
    end

    context 'when employee views own growth experiences' do
      let(:own_assignment) { create(:assignment, company: organization, title: 'Solo Project') }

      before do
        sign_in_as_teammate_for_request(employee, organization)
        create(
          :assignment_tenure,
          teammate: employee_teammate,
          assignment: own_assignment,
          anticipated_energy_percentage: 50,
          ended_at: nil
        )
      end

      it 'shows danger summary without bypass link' do
        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('alert-danger')
        expect(response.body).to include('add up to 50%')
        expect(response.body).to include('managerial hierarchy')

        # View switcher may still deep-link Set Assignments; the energy alert itself must not.
        alert_html = Nokogiri::HTML(response.body).at_css('.my-growth-experiences-summary-alert')&.to_html.to_s
        expect(alert_html).not_to include('assignment_tenure_check_in_bypass')
      end
    end

    context 'when peer (no hierarchy) views another employee' do
      before { sign_in_as_teammate_for_request(peer, organization) }

      it 'denies my_growth/experiences' do
        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to redirect_to(root_path)
        expect(flash[:alert]).to be_present
      end
    end

    context 'when unauthenticated' do
      it 'redirects to login' do
        get my_growth_experiences_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to redirect_to(login_path)
      end
    end
  end

  describe 'PATCH update_next_goal_position' do
    let(:title) { create(:title, company: organization) }
    let(:position_level) { create(:position_level, position_major_level: title.position_major_level) }
    let(:position) { create(:position, title: title, position_level: position_level) }

    before do
      employee_teammate.employment_tenures.active.first&.update!(manager_teammate: manager_teammate)
      sign_in_as_teammate_for_request(manager, organization)
    end

    it 'updates next_goal_position_id' do
      patch update_next_goal_position_organization_company_teammate_path(organization, employee_teammate),
            params: { next_goal_position_id: position.id }
      expect(response).to redirect_to(my_growth_position_change_organization_company_teammate_path(organization, employee_teammate))
      expect(employee_teammate.reload.next_goal_position_id).to eq(position.id)
    end

    it 'resets next_goal_position_id to current position when blank' do
      current_position = employee_teammate.employment_tenures.active.first.position
      employee_teammate.update!(next_goal_position: position)
      patch update_next_goal_position_organization_company_teammate_path(organization, employee_teammate),
            params: { next_goal_position_id: '' }
      expect(employee_teammate.reload.next_goal_position_id).to eq(current_position.id)
    end

    context 'when position is for another company' do
      let(:other_title) { create(:title, company: other_organization) }
      let(:other_level) { create(:position_level, position_major_level: other_title.position_major_level) }
      let(:other_position) { create(:position, title: other_title, position_level: other_level) }

      it 'rejects the update' do
        employee_teammate.update!(next_goal_position: position)
        patch update_next_goal_position_organization_company_teammate_path(organization, employee_teammate),
              params: { next_goal_position_id: other_position.id }
        expect(employee_teammate.reload.next_goal_position_id).to eq(position.id)
        expect(flash[:alert]).to be_present
      end
    end
  end
end
