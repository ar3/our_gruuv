# frozen_string_literal: true

require "rails_helper"

RSpec.describe Milestones::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person, first_name: "Ada", last_name: "Lovelace") }
  let(:ability) { create(:ability, company: organization, name: "Systems Thinking") }

  it "labels ability, person, timeframe, and my-milestones without raw ids" do
    pills = described_class.pills(
      organization: organization,
      params: {
        attained: "me",
        timeframe: "last_30_days",
        ability: ability.id,
        person: person.id,
        privacy: "private",
        milestone_level: 3
      }
    )
    labels = pills.map(&:label)
    expect(labels).to include(
      "My milestones",
      "Last 30 days",
      "Systems Thinking",
      person.display_name,
      "Private",
      "Level 3"
    )
    expect(labels).not_to include("Ability #{ability.id}")
    expect(labels).not_to include("Person #{person.id}")
  end

  it "returns All when only chrome params remain" do
    pills = described_class.pills(
      organization: organization,
      params: { view: "wall_badge", sort: "attained_at", direction: "desc", spotlight: "none" }
    )
    expect(pills.map(&:label)).to eq(["All"])
  end
end
