require 'rails_helper'

RSpec.describe 'Company teammate complete_picture page', type: :request do
  let(:organization) { create(:organization) }
  let(:manager) { create(:person) }
  let(:manager_teammate) { create(:teammate, :employment_manager, person: manager, organization: organization) }
  let(:employee) { create(:person, preferred_name: 'Sam C.', first_name: 'Samantha', last_name: 'Cartwright') }
  let(:employee_teammate) { create(:teammate, person: employee, organization: organization) }
  let(:assignment) { create(:assignment, company: organization, title: 'Build Widget') }

  before do
    create(:employment_tenure, teammate: manager_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: employee_teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    manager_teammate.update!(first_employed_at: 1.year.ago)
    employee_teammate.update!(first_employed_at: 1.year.ago)
    sign_in_as_teammate_for_request(manager, organization)
  end

  describe 'GET /organizations/:organization_id/company_teammates/:id/complete_picture' do
    context 'with an active assignment tenure and finalized check-in' do
      before do
        create(:assignment_tenure, teammate: employee_teammate, assignment: assignment)
        create(:assignment_check_in, :finalized, teammate: employee_teammate, assignment: assignment)
      end

      it 'groups assignment outcomes by type' do
        create(:assignment_outcome, assignment: assignment, outcome_type: 'quantitative', description: 'Item 10 ships')
        create(:assignment_outcome, assignment: assignment, outcome_type: 'quantitative', description: 'Item 2 ships')
        create(:assignment_outcome, :sentiment, assignment: assignment, description: 'Team agrees: we are clear')

        get complete_picture_organization_company_teammate_path(organization, employee_teammate)

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Quantitative Outcomes')
        expect(response.body).to include('Sentiment Outcomes')
        expect(response.body).not_to include('Required Activities/Outputs')
        expect(response.body.index('Item 2 ships')).to be < response.body.index('Item 10 ships')
      end

      it 'shows the employee casual name and assignment check-in link' do
        get complete_picture_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Next check-in:')
        expect(response.body).to include(organization_company_teammate_check_ins_path(organization, employee_teammate))
        expect(response.body).to include('Sam C.')
        expect(response.body).to include('True Job Description (JD) (manager view)')
        expect(response.body).to include('real job description')
        expect(response.body).not_to include('Complete Picture View')
        expect(response.body).to include('Print / Sign')
        expect(response.body).to include(organization_company_teammate_job_description_acknowledgements_path(organization, employee_teammate))
        expect(response.body).to include('Assignment check-in')
        expect(response.body).to include(organization_teammate_assignment_path(organization, employee_teammate, assignment))
        expect(response.body).not_to include('View Assignment')
        expect(response.body).not_to include('Manage Tenures')

        expect(response.body).to include('assignment-card-action-footer')
        expect(response.body).to include('Add a win/challenge/note (OGO)')
        expect(response.body).to satisfy { |html|
          html.include?('choose_manage_goals') ||
            html.include?('assignment-card-action-footer__read-only-hit')
        }
      end

      it 'includes check-in summary popover markup for the three sentences' do
        get complete_picture_organization_company_teammate_path(organization, employee_teammate)
        expect(response.body).to include('data-bs-toggle="popover"')
        expect(response.body).to include('Meeting')
      end
    end

    context 'with department, manager, observations, and goals on the profile teammate' do
      let(:department) { create(:department, company: organization, name: 'Engineering Dept') }
      let(:employee_position) { employee_teammate.employment_tenures.find_by(ended_at: nil).position }

      before do
        employee_position.title.update!(department: department)
        employee_teammate.employment_tenures.find_by(ended_at: nil).update!(manager_teammate: manager_teammate)

        obs = build(:observation, :public_to_company, company: organization, observer: employee, published_at: Time.current)
        obs.observees.clear
        obs.observees.build(teammate: manager_teammate)
        obs.save!

        create(:goal, owner: employee_teammate, creator: employee_teammate, started_at: Time.current, company: organization)
      end

      it 'renders the 8/4 layout, spotlight, department and manager links, growth, and observations card' do
        get complete_picture_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)

        expect(response.body).to include('col-lg-8')
        expect(response.body).to include('col-lg-4')
        expect(response.body).to include('Spotlight')
        expect(response.body).to match(/total position/i)
        expect(response.body).to include('held at')
        expect(response.body).to include(organization.display_name)
        expect(response.body).to include(organization_seats_path(organization))

        expect(response.body).to include('Department:')
        expect(response.body).to include('Engineering Dept')
        expect(response.body).to include(organization_department_path(organization, department))

        expect(response.body).to include('Manager:')
        expect(response.body).to include(internal_organization_company_teammate_path(organization, manager_teammate))

        expect(response.body).to include('Position Level')
        expect(response.body).to include('Earliest start day:')
        expect(response.body).to include('In this position since:')

        expect(response.body).to include(organization_position_path(organization, employee_position))

        expect(response.body).to include('Next check-in:')
        expect(response.body).to include(organization_company_teammate_check_ins_path(organization, employee_teammate))

        expect(response.body).to include(my_growth_goals_organization_company_teammate_path(organization, employee_teammate))
        expect(response.body).to include('Growth:')
        expect(response.body).to match(/1 active goal/i)

        expect(response.body).to include('Observations')
        expect(response.body).to match(/given/)
        expect(response.body).to match(/received/)
        expect(response.body).to include("involving_teammate_id=#{employee_teammate.id}")
        expect(response.body).to include('All observations involving this teammate')
      end
    end

    context 'with earned milestones' do
      let(:ability_zebra) { create(:ability, company: organization, name: 'Zebra Skill', created_by: manager, updated_by: manager) }
      let(:ability_alpha) { create(:ability, company: organization, name: 'Alpha Skill', created_by: manager, updated_by: manager) }

      before do
        create(:teammate_milestone,
          company_teammate: employee_teammate,
          ability: ability_zebra,
          milestone_level: 1,
          attained_at: 3.months.ago.to_date,
          certifying_teammate: manager_teammate)
        create(:teammate_milestone,
          company_teammate: employee_teammate,
          ability: ability_zebra,
          milestone_level: 2,
          attained_at: 2.months.ago.to_date,
          certification_note: 'Great work on demos.',
          certifying_teammate: manager_teammate)
        create(:teammate_milestone,
          company_teammate: employee_teammate,
          ability: ability_alpha,
          milestone_level: 1,
          attained_at: 1.month.ago.to_date,
          certifying_teammate: manager_teammate)
      end

      it 'renders per-ability milestone cards with links, Earned captions, popovers, and no ability admin buttons' do
        get complete_picture_organization_company_teammate_path(organization, employee_teammate)
        expect(response).to have_http_status(:success)
        expect(response.body).to include('Earned milestones')
        expect(response.body).to include('complete-picture-ability-milestone-card')
        expect(response.body).to include('Alpha Skill')
        expect(response.body).to include('Zebra Skill')
        expect(response.body).to include(organization_teammate_ability_path(organization, employee_teammate, ability_alpha))
        expect(response.body).to include('Last milestone earned')
        expect(response.body).to include('Demonstrated (Milestone 1)')
        expect(response.body).to include('Established (Milestone 2)')
        expect(response.body).to include('bi-patch-check-fill')
        expect(response.body).to include('data-bs-toggle="popover"')
        expect(response.body).to include('Awarded by:')
        expect(response.body).to include('Great work on demos.')
        expect(response.body).not_to include('View All Abilities')
        expect(response.body).not_to include('Create New Ability')

        expect(response.body.scan('my-growth-experience-day-to-day-stack').size).to be >= 2
        expect(response.body.scan('assignment-card-action-footer').size).to be >= 2
        expect(response.body).to include('Add a win/challenge/note (OGO)')
        # Goal half: link when audit? allows goal flow; otherwise read-only strip (same label text)
        expect(response.body).to match(/choose_manage_goals|assignment-card-action-footer__read-only-hit|Set goal for Sam C/)
      end
    end
  end
end
