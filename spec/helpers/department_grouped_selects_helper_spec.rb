# frozen_string_literal: true

require "rails_helper"

RSpec.describe DepartmentGroupedSelectsHelper, type: :helper do
  let(:organization) { create(:organization) }

  describe "#assignments_grouped_options_for_select" do
    it "groups company-wide first, then departments by name, titles within group" do
      dept = create(:department, company: organization, name: "Engineering")
      company_wide = create(:assignment, company: organization, title: "Zulu Work", department: nil)
      in_dept = create(:assignment, company: organization, title: "Alpha Work", department: dept)
      other = create(:assignment, company: organization, title: "Beta Work", department: dept)

      html = helper.assignments_grouped_options_for_select([in_dept, company_wide, other])

      expect(html).to include("Company-wide")
      expect(html).to include("optgroup")
      expect(html.index("Company-wide")).to be < html.index("Alpha Work")
      expect(html.index("Alpha Work")).to be < html.index("Beta Work")
    end
  end

  describe "#abilities_grouped_options_for_select" do
    it "groups company-wide first, then departments by name, ability names within group" do
      dept = create(:department, company: organization, name: "Engineering")
      company_wide = create(:ability, company: organization, name: "Zulu Skill", department: nil)
      in_dept = create(:ability, company: organization, name: "Alpha Skill", department: dept)
      other = create(:ability, company: organization, name: "Beta Skill", department: dept)

      html = helper.abilities_grouped_options_for_select([in_dept, company_wide, other])

      expect(html).to include("Company-wide")
      expect(html).to include("optgroup")
      expect(html.index("Company-wide")).to be < html.index("Alpha Skill")
      expect(html.index("Alpha Skill")).to be < html.index("Beta Skill")
    end

    it "orders department groups by full unfurled department name" do
      parent = create(:department, company: organization, name: "Zebra Parent")
      child = create(:department, company: organization, name: "Alpha Child", parent_department: parent)
      early = create(:department, company: organization, name: "Beta Root")
      in_child = create(:ability, company: organization, name: "Child Skill", department: child)
      in_early = create(:ability, company: organization, name: "Early Skill", department: early)

      html = helper.abilities_grouped_options_for_select([in_child, in_early])

      expect(html.index("Beta Root")).to be < html.index("Zebra Parent &gt; Alpha Child")
    end
  end

  describe "#teams_grouped_options_for_select" do
    it "prefixes teams with unfurled department and sorts by that label" do
      parent = create(:department, company: organization, name: "Ops")
      child = create(:department, company: organization, name: "Support", parent_department: parent)
      company_wide = create(:team, company: organization, department: nil, name: "All Hands")
      nested = create(:team, company: organization, department: child, name: "Tier 1")

      html = helper.teams_grouped_options_for_select([nested, company_wide])

      expect(html).to include("Company-wide · All Hands")
      expect(html).to include("Ops &gt; Support · Tier 1")
      expect(html.index("Company-wide · All Hands")).to be < html.index("Ops &gt; Support · Tier 1")
    end
  end
end
