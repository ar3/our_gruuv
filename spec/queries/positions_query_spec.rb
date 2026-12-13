# frozen_string_literal: true

require "rails_helper"

RSpec.describe PositionsQuery do
  let(:organization) { create(:organization, :company) }
  let(:pml) { create(:position_major_level) }
  let(:level_1) { create(:position_level, position_major_level: pml, level: "1.1") }
  let(:level_2) { create(:position_level, position_major_level: pml, level: "1.2") }
  let(:level_3) { create(:position_level, position_major_level: pml, level: "1.3") }
  let(:title_three) { create(:title, company: organization, position_major_level: pml, external_title: "Three Positions") }
  let(:title_one) { create(:title, company: organization, position_major_level: pml, external_title: "One Position") }
  let!(:position_a) { create(:position, title: title_three, position_level: level_1) }
  let!(:position_b) { create(:position, title: title_three, position_level: level_2) }
  let!(:position_c) { create(:position, title: title_three, position_level: level_3) }
  let!(:position_lonely) { create(:position, title: title_one, position_level: level_1) }

  describe "#current_sort_field and #current_direction" do
    it "defaults to name ascending" do
      query = described_class.new(organization, {})
      expect(query.current_sort_field).to eq("name")
      expect(query.current_direction).to eq("asc")
    end

    it "maps legacy created_at_asc" do
      query = described_class.new(organization, { sort: "created_at_asc" })
      expect(query.current_sort_field).to eq("created_at")
      expect(query.current_direction).to eq("asc")
    end

    it "uses separate direction for created_at" do
      query = described_class.new(organization, { sort: "created_at", direction: "asc" })
      expect(query.current_sort_field).to eq("created_at")
      expect(query.current_direction).to eq("asc")
    end
  end

  describe "#current_spotlight" do
    it "defaults to none" do
      expect(described_class.new(organization, {}).current_spotlight).to eq("none")
    end

    it "accepts high_assignment_count and recently_created" do
      expect(described_class.new(organization, { spotlight: "high_assignment_count" }).current_spotlight)
        .to eq("high_assignment_count")
      expect(described_class.new(organization, { spotlight: "recently_created" }).current_spotlight)
        .to eq("recently_created")
    end
  end

  describe "#titles_for_index" do
    it "filters titles with exactly 3 positions" do
      titles = described_class.new(organization, { titles_position_count: "exactly_3" }).titles_for_index
      expect(titles.map(&:id)).to eq([title_three.id])
    end

    it "filters titles with less than 3 positions" do
      titles = described_class.new(organization, { titles_position_count: "less_than_3" }).titles_for_index
      expect(titles.map(&:id)).to eq([title_one.id])
    end

    it "filters positions with assignments" do
      create(:position_assignment, :required, position: position_a)
      titles = described_class.new(organization, { has_assignments: "with" }).titles_for_index
      position_ids = titles.flat_map { |title| title.positions.map(&:id) }
      expect(position_ids).to eq([position_a.id])
    end

    it "filters positions without assignments" do
      create(:position_assignment, :required, position: position_a)
      titles = described_class.new(organization, { has_assignments: "without" }).titles_for_index
      position_ids = titles.flat_map { |title| title.positions.map(&:id) }
      expect(position_ids).to include(position_b.id, position_c.id, position_lonely.id)
      expect(position_ids).not_to include(position_a.id)
    end
  end

  describe "#spotlight_stats" do
    it "builds high assignment count stats" do
      create_list(:position_assignment, 2, :required, position: position_a)
      create(:position_assignment, :required, position: position_b)
      stats = described_class.new(organization, { spotlight: "high_assignment_count" }).spotlight_stats

      expect(stats[:total_positions]).to eq(4)
      expect(stats[:with_assignments]).to eq(2)
      expect(stats[:without_assignments]).to eq(2)
      expect(stats[:top_positions].first[:position]).to eq(position_a)
      expect(stats[:top_positions].first[:count]).to eq(2)
    end

    it "builds recently created stats" do
      position_a.update_columns(created_at: 5.days.ago)
      position_lonely.update_columns(created_at: 60.days.ago)
      stats = described_class.new(organization, { spotlight: "recently_created" }).spotlight_stats

      expect(stats[:created_last_30_days]).to be >= 1
      expect(stats[:created_last_90_days]).to be >= 2
      expect(stats[:recent_positions].first[:position]).to be_a(Position)
    end
  end
end
