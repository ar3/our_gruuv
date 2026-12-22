# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::Employees ability coverage & Ability show summary", type: :request do
  let(:company) { create(:organization, :company) }
  let(:viewer_person) { create(:person) }
  let!(:viewer_teammate) do
    create(:company_teammate, person: viewer_person, organization: company, first_employed_at: 1.year.ago)
  end
  let(:ability) { create(:ability, company: company, name: "Facilitation") }
  let(:other_ability) { create(:ability, company: company, name: "Ruby") }

  before do
    sign_in_as_teammate_for_request(viewer_person, company)
  end

  def create_active_holder(first_name:, last_name:, level:, attained_at:, published: true, ability_record: ability)
    person = create(:person, first_name: first_name, last_name: last_name)
    teammate = create(:company_teammate, person: person, organization: company, first_employed_at: 1.year.ago)
    create(
      :teammate_milestone,
      company_teammate: teammate,
      ability: ability_record,
      milestone_level: level,
      attained_at: attained_at,
      certifying_teammate: viewer_teammate,
      published_at: (published ? attained_at : nil)
    )
    teammate
  end

  describe "GET /organizations/:organization_id/abilities/:id" do
    it "shows level counts, top 3 holders, deduped 3 most recent, excludes terminated, and links to filtered Teammates" do
      create_active_holder(first_name: "Alice", last_name: "TopFive", level: 5, attained_at: 60.days.ago)
      create_active_holder(first_name: "Bob", last_name: "TopFour", level: 4, attained_at: 50.days.ago, published: false)
      create_active_holder(first_name: "Cara", last_name: "TopThree", level: 3, attained_at: 40.days.ago)
      create_active_holder(first_name: "Dan", last_name: "RecentOne", level: 1, attained_at: 2.days.ago)

      terminated_person = create(:person, first_name: "Zed", last_name: "Former")
      terminated_teammate = create(
        :company_teammate,
        person: terminated_person,
        organization: company,
        first_employed_at: 2.years.ago,
        last_terminated_at: 1.month.ago
      )
      create(
        :teammate_milestone,
        company_teammate: terminated_teammate,
        ability: ability,
        milestone_level: 5,
        attained_at: 1.day.ago,
        certifying_teammate: viewer_teammate
      )

      get organization_ability_path(company, ability)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("See all 4 teammates with a milestone in Facilitation")
      expect(response.body).to include("Top holders")
      expect(response.body).to include("Most recent")
      expect(response.body).to include("Alice")
      expect(response.body).to include("Bob")
      expect(response.body).to include("Cara")
      expect(response.body).to include("Dan")
      expect(response.body).not_to include("Zed")
      expect(response.body).to include("spotlight=ability_coverage")
      expect(response.body).to include("view=ability_milestones")
      expect(response.body.index(">M1<")).to be < response.body.index(">M5<")
    end
  end

  describe "GET /organizations/:organization_id/employees with ability filter, spotlight, and view" do
    it "filters by ability and min_milestone_level, shows human filter pill, coverage spotlight, and milestones table" do
      holder_high = create_active_holder(first_name: "Alice", last_name: "Expert", level: 4, attained_at: 10.days.ago)
      create_active_holder(first_name: "Ben", last_name: "Starter", level: 1, attained_at: 5.days.ago)

      tenure = create(:employment_tenure, company_teammate: holder_high, company: company, started_at: 6.months.ago, ended_at: nil)
      create(:position_ability, position: tenure.position, ability: ability, milestone_level: 4)

      get organization_employees_path(
        company,
        status: "active",
        ability_id: ability.id,
        min_milestone_level: 3,
        spotlight: "ability_coverage",
        view: "ability_milestones",
        sort: "milestone_level",
        direction: "desc"
      )

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Ability: Facilitation (M3+)")
      expect(response.body).to include("Alice Expert")
      expect(response.body).not_to include("Ben Starter")
      expect(response.body).not_to include("Single-holder risk")
      expect(response.body).to include("Meets")
      expect(response.body.index(">M1<")).to be < response.body.index(">M5<")
    end

    it "shows empty-state guidance with recently awarded and most awarded abilities when no ability filter is set" do
      create_active_holder(first_name: "Alice", last_name: "One", level: 3, attained_at: 1.day.ago, ability_record: ability)
      create_active_holder(first_name: "Bob", last_name: "Two", level: 2, attained_at: 10.days.ago, ability_record: other_ability)

      get organization_employees_path(company, spotlight: "ability_coverage")

      expect(response).to have_http_status(:success)
      expect(response.body).to include("This spotlight is intended to work with an ability selected.")
      expect(response.body).to include("Last 3 awarded abilities")
      expect(response.body).to include("3 most awarded abilities")
      expect(response.body).to include("Facilitation")
      expect(response.body).to include("Ruby")
    end
  end

  describe "GET /organizations/:organization_id/employees/customize_view" do
    it "includes ability filter, Ability Milestones view, and Ability Coverage spotlight options" do
      ability # ensure created
      get customize_view_organization_employees_path(company)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Ability Milestone")
      expect(response.body).to include("Ability Milestones")
      expect(response.body).to include("Ability Coverage")
    end
  end
end
