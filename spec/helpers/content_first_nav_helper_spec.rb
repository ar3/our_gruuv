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
      allow(helper).to receive(:one_thing_label_for).with(teammate).and_return("My One Clarity Action")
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
          view_company_preferences?: true,
          inboxes?: true
        )
      )
      allow(helper).to receive(:policy).with(teammate).and_return(double(view_check_ins?: true))
      allow(helper).to receive(:policy).with(an_instance_of(OneOnOneLink)).and_return(double(show?: true))
      allow(helper).to receive(:policy).with(Huddle).and_return(double(show?: true))
      allow(helper).to receive(:policy).with(:kudos).and_return(double(view_dashboard?: true))
    end
  end

  describe "#content_first_everyday_menu_items" do
    it "includes locked Everyday destinations and not About Me or TODOs" do
      labels = helper.content_first_everyday_menu_items.map { |i| i[:label] }

      expect(labels).to include("OG Academy", "My One Clarity Action", "Inboxes", "Goals", "Observations (OGO)", "Check-ins", "Assignments", "Teammates")
      expect(labels).to include("#{organization.name} Library")
      expect(labels).not_to include("About Me", "TODOs", "Get Shit Done")
    end
  end

  describe "#content_first_also_menu_items" do
    it "parks About Me and includes OG Health" do
      labels = helper.content_first_also_menu_items.map { |i| i[:label] }

      expect(labels).to include("About Me", "OG Health", "Insights", "Explore MAAP", "Sitemap")
    end

    it "lands Explore MAAP on the MAAP hub and Admin on the Admin Directory" do
      items = helper.content_first_also_menu_items
      explore = items.find { |item| item[:key] == :explore_maap }
      admin = items.find { |item| item[:key] == :admin }

      expect(explore[:path]).to eq(organization_maap_hub_path(organization))
      expect(admin[:path]).to eq(organization_admin_directory_path(organization))
    end

    it "lands Check-ins on the required-items list" do
      check_ins = helper.content_first_everyday_menu_items.find { |item| item[:key] == :check_ins }

      expect(check_ins).to be_present
      expect(check_ins[:path]).to eq(organization_check_ins_path(organization))
    end

    it "lands Huddles on the All Huddles directory" do
      huddles = helper.content_first_also_menu_items.find { |item| item[:key] == :huddles }

      expect(huddles).to be_present
      expect(huddles[:path]).to eq(organization_huddles_path(organization))
      expect(huddles[:active_check]).to be_present
    end

    it "lands the points Center on Directory" do
      center = helper.content_first_also_menu_items.find { |item| item[:key] == :kudos_center }

      expect(center).to be_present
      expect(center[:label]).to eq(helper.kudos_center_series_label)
      expect(center[:path]).to eq(organization_kudos_points_center_path(organization))
      expect(center[:active_check]).to be_present
    end
  end

  describe "#content_first_next_links" do
    before do
      allow(helper).to receive(:controller_path).and_return("organizations/assignments")
      allow(helper).to receive(:action_name).and_return("index")
      allow(helper).to receive(:request).and_return(
        instance_double(ActionDispatch::Request, path: organization_assignments_path(organization))
      )
    end

    it "suggests object/lens pivots on an Assignments list page" do
      labels = helper.content_first_next_links.map { |l| l[:label] }
      expect(labels).to include(a_string_matching(/Assignments · /))
    end

    it "returns at most two links and never the current page" do
      links = helper.content_first_next_links(limit: 2)
      expect(links.size).to be <= 2
      expect(links.map { |l| l[:path] }).not_to include(organization_assignments_path(organization))
    end

    it "does not treat a teammate Clarity Check-ins hub as Check-ins List" do
      hub_path = hub_organization_company_teammate_check_ins_path(organization, teammate)
      allow(helper).to receive(:controller_path).and_return("organizations/company_teammates/check_ins")
      allow(helper).to receive(:action_name).and_return("hub")
      allow(helper).to receive(:request).and_return(
        instance_double(ActionDispatch::Request, path: hub_path)
      )

      expect(helper.send(:content_first_current_object_lens)).to eq([nil, nil])

      labels = helper.content_first_next_links(limit: 10).map { |link| link[:label] }

      expect(labels).to include("Check-ins")
      expect(labels.grep(/Check-ins · /)).to be_empty
    end
  end

  describe "#content_first_recent_links" do
    let(:assignments_path) { organization_assignments_path(organization) }
    let(:goals_path) { organization_goals_path(organization) }
    let(:obs_path) { organization_observations_path(organization) }

    before do
      allow(helper).to receive(:request).and_return(
        instance_double(ActionDispatch::Request, path: assignments_path)
      )
      without_partial_double_verification do
        allow(helper).to receive(:sidebar_recent_page_visits).and_return(
          [
            OpenStruct.new(page_title: "Assignments", url: assignments_path),
            OpenStruct.new(page_title: "Goals", url: goals_path),
            OpenStruct.new(page_title: "Goals again", url: "#{goals_path}?view=list"),
            OpenStruct.new(page_title: "Observations", url: obs_path)
          ]
        )
      end
    end

    it "excludes current page, Likely Next paths, and duplicate destinations; caps at two" do
      links = helper.content_first_recent_links(limit: 2, exclude_paths: [goals_path])
      expect(links.map { |l| l[:label] }).to eq(["Observations"])
      expect(links.size).to be <= 2
    end
  end
end

