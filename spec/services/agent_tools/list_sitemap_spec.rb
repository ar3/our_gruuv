# frozen_string_literal: true

require "rails_helper"

RSpec.describe AgentTools::ListSitemap, type: :service do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization) }
  let(:context) do
    AgentTools::Context.new(
      organization: organization,
      person: person,
      company_teammate: teammate
    )
  end

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
  end

  it "returns permission-filtered sitemap sections with labels, paths, goals, and also_known_as" do
    result = described_class.call(context: context)

    expect(result.ok?).to be(true)
    expect(result.data[:page_count]).to be > 0
    expect(result.data[:sections]).to be_present

    pages = result.data[:sections].flat_map { |section| section[:pages] }
    sitemap_page = pages.find { |page| page[:label] == "Sitemap" }
    expect(sitemap_page).to include(
      :path,
      :section,
      :goal,
      :also_known_as
    )
    expect(sitemap_page[:also_known_as]).to include("sitemap")
    expect(sitemap_page[:path]).to include("/sitemap")
  end

  it "lists Award Milestone for a single-person award" do
    result = described_class.call(context: context)
    pages = result.data[:sections].flat_map { |section| section[:pages] }
    award = pages.find { |page| page[:label] == "Award Milestone" }

    expect(award).to be_present
    expect(award[:goal]).to include("Award one person's Ability milestone")
    expect(award[:path]).to include("/teammate_milestones/new")
    expect(award[:also_known_as]).to include("award", "milestone")
  end

  it "lists Grow by Abilities for the signed-in teammate" do
    result = described_class.call(context: context)
    pages = result.data[:sections].flat_map { |section| section[:pages] }
    grow_by_abilities = pages.find { |page| page[:label] == "Grow by Abilities" }

    expect(grow_by_abilities).to be_present
    expect(grow_by_abilities[:path]).to include("/company_teammates/#{teammate.id}/my_growth/abilities")
    expect(grow_by_abilities[:also_known_as]).to include("grow", "abilities", "milestones", "award")
  end

  it "describes bulk award as a manager override after calibration and Grow by Abilities" do
    teammate.update!(can_manage_employment: true)
    result = described_class.call(context: context)
    pages = result.data[:sections].flat_map { |section| section[:pages] }
    bulk = pages.find { |page| page[:label] == "Bulk award milestones" }

    expect(bulk).to be_present
    expect(bulk[:goal]).to include("Manager override")
    expect(bulk[:goal]).to include("calibration")
    expect(bulk[:goal]).to include("Grow by Abilities")
    expect(bulk[:also_known_as]).to include("bulk", "award", "milestones", "override")
    expect(bulk[:also_known_as]).not_to include("awards")
  end
end
