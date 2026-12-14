# frozen_string_literal: true

require "rails_helper"

RSpec.describe ContentFirstNavHelper, type: :helper do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) do
    create(:teammate, person: person, organization: organization, first_employed_at: 1.month.ago, last_terminated_at: nil)
  end

  before do
    without_partial_double_verification do
      allow(helper).to receive(:current_organization).and_return(organization)
      allow(helper).to receive(:current_company).and_return(organization)
      allow(helper).to receive(:current_person).and_return(person)
      allow(helper).to receive(:current_company_teammate).and_return(teammate)
      allow(helper).to receive(:company_label_for).and_return("Get Shit Done")
      allow(helper).to receive(:one_thing_label_for).with(teammate).and_return("My One Thing")
      allow(helper).to receive(:policy).with(organization).and_return(
        double(
          show?: true,
          protect_flow?: true,
          view_observations?: true,
          view_goals?: true,
          goals_health?: true,
          teams_health?: true,
          observations_health?: true,
          check_ins_health?: true,
          view_abilities?: true,
          abilities_health?: true,
          milestones_health?: true,
          view_assignments?: true,
          assignments_health?: true,
          clarity_library_health?: true,
          view_aspirations?: true,
          values_health?: true,
          view_titles?: true,
          positions_health?: true,
          view_seats?: true,
          seats_health?: true,
          departments_health?: true,
          view_company_preferences?: true
        )
      )
      allow(helper).to receive(:policy).with(teammate).and_return(double(view_check_ins?: true))
      allow(helper).to receive(:policy).with(an_instance_of(OneOnOneLink)).and_return(double(show?: true))
      allow(helper).to receive(:policy).with(Huddle).and_return(double(show?: true))
    end
  end

  describe "#content_first_everyday_menu_items" do
    it "includes locked Everyday destinations and not About Me or TODOs" do
      labels = helper.content_first_everyday_menu_items.map { |i| i[:label] }

      expect(labels).to include("OG Academy", "My One Thing", "Get Shit Done", "Goals", "Observations (OGO)", "Assignments", "Teammates")
      expect(labels).to include("#{organization.name} Library")
      expect(labels).not_to include("About Me", "TODOs")
    end
  end

  describe "#content_first_also_menu_items" do
    it "parks About Me and includes OG Health" do
      labels = helper.content_first_also_menu_items.map { |i| i[:label] }

      expect(labels).to include("About Me", "OG Health", "Insights", "Explore MAAP", "Sitemap")
    end
  end

  describe "#content_first_next_links" do
    it "suggests object/lens pivots on an Assignments list page" do
      allow(helper).to receive(:controller_path).and_return("organizations/assignments")
      allow(helper).to receive(:action_name).and_return("index")

      labels = helper.content_first_next_links.map { |l| l[:label] }
      expect(labels).to include(a_string_matching(/Assignments · /))
    end
  end
end
