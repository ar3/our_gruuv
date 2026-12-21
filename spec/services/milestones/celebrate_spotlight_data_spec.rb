# frozen_string_literal: true

require "rails_helper"

RSpec.describe Milestones::CelebrateSpotlightData do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization, :company) }
  let(:ruby) { create(:ability, company: organization, name: "Ruby") }
  let(:design) { create(:ability, company: organization, name: "Design") }
  let(:alice) { CompanyTeammate.find(create(:teammate, organization: organization).id) }
  let(:bob) { CompanyTeammate.find(create(:teammate, organization: organization).id) }
  let(:carol) { CompanyTeammate.find(create(:teammate, organization: organization).id) }
  let(:certifier) { CompanyTeammate.find(create(:teammate, organization: organization).id) }
  let(:other_certifier) { CompanyTeammate.find(create(:teammate, organization: organization).id) }
  let(:cosigner) { CompanyTeammate.find(create(:teammate, organization: organization).id) }

  def milestone(teammate:, ability:, level:, attained_at:, certifying: certifier, award: nil, published: true)
    create(:teammate_milestone, teammate: teammate, ability: ability, milestone_level: level,
                                certifying_teammate: certifying, attained_at: attained_at, milestone_award: award,
                                published_at: (published ? Time.current : nil),
                                published_by_teammate: (published ? certifying : nil))
  end

  def data(params = {})
    MilestonesQuery.new(organization, params).spotlight_data
  end

  describe "#quarter_level_ups" do
    it "lists this quarter's level ups once per award, highest level first" do
      travel_to(Date.current.beginning_of_quarter + 30.days) do
        award = create(:milestone_award, teammate: alice, ability: ruby, certifying_teammate: certifier, official_milestone_level: 3)
        (1..3).each { |level| milestone(teammate: alice, ability: ruby, level: level, attained_at: 2.days.ago, award: award) }
        bob_ms = milestone(teammate: bob, ability: design, level: 1, attained_at: 5.days.ago)
        milestone(teammate: carol, ability: design, level: 1, attained_at: Date.current.beginning_of_quarter - 3.days)

        level_ups = data.quarter_level_ups

        expect(level_ups.map { |m| [m.teammate_id, m.milestone_level] }).to eq([[alice.id, 3], [bob.id, 1]])
        expect(level_ups).to include(bob_ms)
      end
    end

    it "ignores the page timeframe" do
      travel_to(Date.current.beginning_of_quarter + 60.days) do
        milestone(teammate: alice, ability: ruby, level: 1, attained_at: 50.days.ago)

        expect(data(timeframe: "last_30_days").quarter_level_ups.size).to eq(1)
      end
    end
  end

  describe "#hall_of_fame" do
    it "includes all-time Milestone 4 and 5 awards only" do
      five = milestone(teammate: alice, ability: ruby, level: 5, attained_at: 3.years.ago)
      four = milestone(teammate: bob, ability: design, level: 4, attained_at: 10.days.ago)
      milestone(teammate: carol, ability: ruby, level: 3, attained_at: 10.days.ago)

      expect(data.hall_of_fame).to eq([five, four])
    end

    it "leaves out private milestones by default" do
      milestone(teammate: alice, ability: ruby, level: 5, attained_at: 1.day.ago, published: false)

      expect(data.hall_of_fame).to be_empty
    end
  end

  describe "#abilities_in_motion" do
    it "counts teammates with open ability goals and awards in the timeframe, busiest first" do
      [alice, bob].each do |owner|
        goal = create(:goal, owner: owner, creator: owner)
        GoalAssociation.create!(goal: goal, associable: design)
      end
      done = create(:goal, owner: carol, creator: carol, completed_at: 1.day.ago)
      GoalAssociation.create!(goal: done, associable: ruby)
      milestone(teammate: carol, ability: ruby, level: 1, attained_at: 5.days.ago)
      milestone(teammate: carol, ability: ruby, level: 2, attained_at: 200.days.ago)

      rows = data.abilities_in_motion

      expect(rows.map { |r| [r.ability.name, r.goal_teammates_count, r.awarded_count] }).to eq([["Design", 2, 0], ["Ruby", 0, 1]])
    end
  end

  describe "#top_awarders and #top_cosigners" do
    it "ranks people by awards, counts a multi-level award once, and names their top ability" do
      award = create(:milestone_award, :cosigned, cosigner: cosigner, teammate: alice, ability: ruby, certifying_teammate: certifier, official_milestone_level: 2)
      (1..2).each { |level| milestone(teammate: alice, ability: ruby, level: level, attained_at: 3.days.ago, award: award) }
      milestone(teammate: bob, ability: ruby, level: 1, attained_at: 4.days.ago)
      milestone(teammate: carol, ability: design, level: 1, attained_at: 4.days.ago)
      milestone(teammate: bob, ability: design, level: 1, attained_at: 4.days.ago, certifying: other_certifier)

      awarders = data.top_awarders
      expect(awarders.map { |a| [a.person.id, a.count] }).to eq([[certifier.person.id, 3], [other_certifier.person.id, 1]])
      expect(awarders.first.top_ability).to eq(ruby)
      expect(awarders.first.top_ability_count).to eq(2)

      cosigners = data.top_cosigners
      expect(cosigners.map { |c| [c.person.id, c.count, c.top_ability] }).to eq([[cosigner.person.id, 1, ruby]])
    end

    it "keeps at most three of each" do
      4.times do |i|
        awarder = CompanyTeammate.find(create(:teammate, organization: organization).id)
        milestone(teammate: alice, ability: create(:ability, company: organization), level: 1, attained_at: (i + 1).days.ago, certifying: awarder)
      end

      expect(data.top_awarders.size).to eq(3)
    end
  end
end
