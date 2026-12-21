# frozen_string_literal: true

require "rails_helper"

RSpec.describe MilestonesQuery do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { CompanyTeammate.find(create(:teammate, person: person, organization: organization).id) }
  let(:other_person) { create(:person) }
  let(:other_teammate) { CompanyTeammate.find(create(:teammate, person: other_person, organization: organization).id) }
  let(:ability) { create(:ability, company: organization, created_by: person, updated_by: person) }
  let(:certifier) { CompanyTeammate.find(create(:teammate, person: create(:person), organization: organization).id) }

  def published_milestone(for_teammate:, attained_at:, level: 1)
    create(
      :teammate_milestone,
      teammate: for_teammate,
      ability: ability,
      milestone_level: level,
      published_at: Time.current,
      published_by_teammate: certifier,
      certifying_teammate: certifier,
      attained_at: attained_at
    )
  end

  describe "#current_timeframe" do
    it "defaults to last_90_days" do
      query = described_class.new(organization, {}, current_person: person)
      expect(query.current_timeframe).to eq("last_90_days")
    end
  end

  describe "sort field and direction" do
    it "defaults to attained_at descending" do
      query = described_class.new(organization, {}, current_person: person)
      expect(query.current_sort_field).to eq("attained_at")
      expect(query.current_direction).to eq("desc")
    end

    it "maps legacy combined sort keys" do
      query = described_class.new(organization, { sort: "person_name_asc" }, current_person: person)
      expect(query.current_sort_field).to eq("person_name")
      expect(query.current_direction).to eq("asc")
    end

    it "accepts field plus direction params" do
      query = described_class.new(
        organization,
        { sort: "milestone_level", direction: "asc" },
        current_person: person
      )
      expect(query.current_sort_field).to eq("milestone_level")
      expect(query.current_direction).to eq("asc")
    end
  end

  describe "attained filter" do
    let!(:mine) { published_milestone(for_teammate: teammate, attained_at: 5.days.ago) }
    let!(:theirs) { published_milestone(for_teammate: other_teammate, attained_at: 3.days.ago, level: 2) }

    it "filters to the current person's milestones" do
      query = described_class.new(organization, { attained: "me" }, current_person: person)
      expect(query.call).to include(mine)
      expect(query.call).not_to include(theirs)
    end
  end

  describe "default timeframe filtering" do
    let!(:recent) { published_milestone(for_teammate: teammate, attained_at: 10.days.ago) }
    let!(:old) { published_milestone(for_teammate: other_teammate, attained_at: 100.days.ago, level: 2) }

    it "applies last_90_days when timeframe is omitted" do
      query = described_class.new(organization, {}, current_person: person)
      expect(query.call).to include(recent)
      expect(query.call).not_to include(old)
    end

    it "shows all time when timeframe=all" do
      query = described_class.new(organization, { timeframe: "all" }, current_person: person)
      expect(query.call).to include(recent)
      expect(query.call).to include(old)
    end
  end

  describe "#current_view and #current_wall_style" do
    it "defaults to the recipient-style wall with no forced style" do
      query = described_class.new(organization, {})
      expect(query.current_view).to eq("wall_recipient")
      expect(query.current_wall_style).to be_nil
      expect(query.wall_view?).to eq(true)
    end

    it "forces the style of a per-style wall" do
      query = described_class.new(organization, { view: "wall_confetti" })
      expect(query.current_view).to eq("wall_confetti")
      expect(query.current_wall_style).to eq("confetti")
    end

    it "maps legacy wall and cards views to the recipient-style wall" do
      expect(described_class.new(organization, { view: "wall" }).current_view).to eq("wall_recipient")
      expect(described_class.new(organization, { view: "cards" }).current_view).to eq("wall_recipient")
    end

    it "has no forced style for table and list" do
      query = described_class.new(organization, { view: "table" })
      expect(query.current_wall_style).to be_nil
      expect(query.wall_view?).to eq(false)
    end
  end

  describe "privacy" do
    let!(:published) { published_milestone(for_teammate: teammate, attained_at: 5.days.ago) }
    let!(:private_mine) do
      create(:teammate_milestone, teammate: teammate, ability: ability, milestone_level: 2, published_at: nil,
                                  certifying_teammate: certifier, attained_at: 4.days.ago)
    end
    let!(:private_theirs) do
      create(:teammate_milestone, teammate: other_teammate, ability: ability, milestone_level: 1, published_at: nil,
                                  certifying_teammate: certifier, attained_at: 4.days.ago)
    end

    it "shows nothing private when no visibility rule is given" do
      expect(described_class.new(organization, { privacy: "private" }).call).to be_empty
    end

    it "shows only private milestones that pass the visibility rule" do
      query = described_class.new(organization, { privacy: "private" }, visible_to: ->(m) { m.teammate_id == teammate.id })
      expect(query.call).to contain_exactly(private_mine)
    end

    it "excludes milestones waiting on a co-sign" do
      award = create(:milestone_award, :pending_cosign, teammate: other_teammate, ability: ability, certifying_teammate: certifier)
      pending = create(:teammate_milestone, teammate: other_teammate, ability: ability, milestone_level: 3, published_at: Time.current,
                                            published_by_teammate: certifier, certifying_teammate: certifier,
                                            attained_at: 2.days.ago, milestone_award: award)

      expect(described_class.new(organization, {}).call).to contain_exactly(published)
      expect(described_class.new(organization, {}).call).not_to include(pending)
    end
  end
end
