require "rails_helper"

RSpec.describe OrganizationSitemap::Builder, type: :model do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: true) }
  let(:context) do
    OrganizationSitemap::Context.new(
      organization: organization,
      teammate: teammate
    )
  end
  let(:builder) { described_class.new(context: context) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
  end

  describe "#entries" do
    it "dedupes pages with the same path" do
      paths = builder.entries.map(&:path)
      expect(paths).to eq(paths.uniq)
    end

    it "includes the sitemap page itself" do
      labels = builder.entries.map(&:label)
      expect(labels).to include("Sitemap")
    end

    it "lists Inboxes series pages outside Beta" do
      labels = builder.entries.map(&:label)
      expect(labels).to include("Inboxes", "Coach Inbox", "MAAP Cleanup Inbox", "Milestone Integrity", "Expectations Compliance")
    end

    it "lists the Check-ins List landing" do
      labels = builder.entries.map(&:label)
      expect(labels).to include("Check-ins")
    end

    it "lists the Huddles series directory and members" do
      labels = builder.entries.map(&:label)
      expect(labels).to include("All Huddles", "My Huddles", "Today's Huddles", "Huddle Review")
    end
  end

  describe "#search" do
    it "finds the abilities page by synonym" do
      results = builder.search("abilities")
      labels = results.map(&:label)
      expect(labels).to include("Milestones & Abilities")
    end

    it "finds the 1:1 hub for the current teammate only" do
      results = builder.search("one on one")
      labels = results.map(&:label)
      expect(labels).to include("My One Clarity Action")
    end

    it "finds bulk award by its override synonym" do
      teammate.update!(can_manage_employment: true)
      results = described_class.new(context: context).search("bulk milestone override")
      labels = results.map(&:label)
      expect(labels).to include("Bulk award milestones")
    end

    it "finds Award Milestone by synonym" do
      results = described_class.new(context: context).search("award milestone")
      labels = results.map(&:label)
      expect(labels).to include("Award Milestone")
    end

    it "finds Grow by Abilities for the signed-in teammate by synonym" do
      results = described_class.new(context: context).search("grow by abilities")
      entry = results.find { |page| page.label == "Grow by Abilities" }
      expect(entry).to be_present
      expect(entry.path).to include("/company_teammates/#{teammate.id}/my_growth/abilities")
    end
  end
end
