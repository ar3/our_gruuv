# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Abilities Core Flow", type: :request do
  let(:company) { create(:organization, :company) }
  let(:person) { create(:person) }
  let!(:company_teammate) do
    CompanyTeammate.create!(
      person: person,
      organization: company,
      can_manage_employment: true,
      can_manage_maap: true,
      first_employed_at: 1.year.ago
    )
  end
  let!(:employee_person) { create(:person, full_name: "John Doe", email: "john@example.com") }
  let!(:employee_teammate) do
    CompanyTeammate.create!(
      person: employee_person,
      organization: company,
      first_employed_at: 1.year.ago
    )
  end

  before do
    sign_in_as_teammate_for_request(person, company)
  end

  describe "CRUD ability on company" do
    it "creates, views on index and show, and updates an ability on the company" do
      get new_organization_ability_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("New Ability")

      post organization_abilities_path(company), params: {
        ability: {
          name: "Ruby Programming",
          description: "Ability to write Ruby applications",
          milestone_1_description: "Basic Ruby syntax",
          milestone_2_description: "Object-oriented programming",
          version_type: "ready"
        }
      }

      ability = Ability.last
      expect(ability.company_id).to eq(company.id)
      expect(ability.name).to eq("Ruby Programming")
      expect(response).to redirect_to(organization_ability_path(company, ability))

      follow_redirect!
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Ruby Programming")
      expect(response.body).to include("Ability to write Ruby applications")

      get organization_abilities_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Ruby Programming")

      patch organization_ability_path(company, ability), params: {
        ability: {
          name: "Advanced Ruby Programming",
          version_type: "clarifying"
        }
      }
      expect(ability.reload.name).to eq("Advanced Ruby Programming")
      expect(response).to redirect_to(organization_ability_path(company, ability))
    end
  end

  describe "Assign milestone to employee" do
    let!(:ability) do
      create(
        :ability,
        company: company,
        name: "Leadership",
        description: "Ability to lead teams",
        milestone_1_description: "Basic leadership",
        milestone_2_description: "Team leadership",
        created_by: person,
        updated_by: person
      )
    end

    before do
      employment_tenure = create(
        :employment_tenure,
        company_teammate: employee_teammate,
        company: company,
        started_at: 1.year.ago,
        ended_at: nil
      )
      employment_tenure.update!(manager_teammate: company_teammate)

      create(
        :employment_tenure,
        company_teammate: company_teammate,
        company: company,
        started_at: 1.year.ago,
        ended_at: nil
      )
    end

    it "surfaces a published milestone across celebrate milestones, complete picture, my growth, and ability show" do
      TeammateMilestone.create!(
        company_teammate: employee_teammate,
        ability: ability,
        milestone_level: 2,
        certifying_teammate: company_teammate,
        attained_at: Date.current,
        published_at: Time.current,
        published_by_teammate_id: company_teammate.id
      )

      get celebrate_milestones_organization_path(company)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("John Doe")
      expect(response.body).to include("Leadership")
      expect(response.body).to include("Milestone 2")

      get complete_picture_organization_company_teammate_path(company, employee_teammate)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Earned milestones")
      expect(response.body).to include("Leadership")
      expect(response.body).to include("Milestone 2")

      get my_growth_experiences_organization_company_teammate_path(company, employee_teammate)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("My Growth")
      expect(response.body).to include("Grow by experiences")

      get organization_ability_path(company, ability)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Teammates with milestone attainments")
      expect(response.body).to include("See all 1 teammate with a milestone in Leadership")
    end
  end
end
