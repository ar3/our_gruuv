# frozen_string_literal: true

require "rails_helper"

RSpec.describe ClarityLibrary::IndexFilterDisplay do
  it "labels draft and relevant filters without ids" do
    pills = described_class.pills(params: { drafts: "publishable", relevant: "me", view: "list" })
    expect(pills.map(&:label)).to eq(["Has drafts I can publish", "Relevant to me"])
  end

  it "returns All when only chrome params remain" do
    pills = described_class.pills(params: { view: "list", sort: "name", spotlight: "none" })
    expect(pills.map(&:label)).to eq(["All"])
  end
end
