# frozen_string_literal: true

require "rails_helper"

RSpec.describe MilestoneCertificates::Context, ".resolved_style_for" do
  let(:organization) { create(:organization) }
  let(:teammate) { create(:teammate, organization: organization) }
  let(:milestone) do
    create(:teammate_milestone, teammate: teammate, ability: create(:ability, company: organization),
                                certifying_teammate: create(:teammate, organization: organization))
  end

  it "lists eight styles in display order" do
    expect(described_class::STYLE_KEYS).to eq(%w[classic photo minimal confetti sticker arcade trophy diploma])
  end

  it "falls back from a saved Badge style, which was retired" do
    milestone.update!(certificate_style: "badge")
    teammate.person.update!(default_certificate_style: "badge")
    expect(described_class.resolved_style_for(milestone)).to eq("classic")
  end

  it "defaults to classic" do
    expect(described_class.resolved_style_for(milestone)).to eq("classic")
  end

  it "uses the person's default when the milestone has no style" do
    teammate.person.update!(default_certificate_style: "sticker")
    expect(described_class.resolved_style_for(milestone)).to eq("sticker")
  end

  it "prefers the milestone's own style over the person's default" do
    teammate.person.update!(default_certificate_style: "sticker")
    milestone.update!(certificate_style: "trophy")
    expect(described_class.resolved_style_for(milestone)).to eq("trophy")
  end

  it "ignores unknown saved styles" do
    milestone.update!(certificate_style: "neon")
    teammate.person.update!(default_certificate_style: "diploma")
    expect(described_class.resolved_style_for(milestone)).to eq("diploma")
  end

  it "keeps photo internally but falls back to classic publicly" do
    milestone.update!(certificate_style: "photo")
    expect(described_class.resolved_style_for(milestone)).to eq("photo")
    expect(described_class.resolved_style_for(milestone, public_view: true)).to eq("classic")
    expect(described_class.new(milestone: milestone, public_view: true).resolved_style).to eq("classic")
  end
end
