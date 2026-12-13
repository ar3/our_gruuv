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
end
