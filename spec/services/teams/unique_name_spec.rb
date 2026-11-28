# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::UniqueName do
  let(:organization) { create(:organization) }

  it "returns the base when unused" do
    expect(described_class.call(organization: organization, base: "Support Maintainers")).to eq("Support Maintainers")
  end

  it "appends (2), (3), ... when the base is taken" do
    create(:team, company: organization, name: "Support Maintainers")
    create(:team, company: organization, name: "Support Maintainers (2)")

    expect(described_class.call(organization: organization, base: "Support Maintainers")).to eq("Support Maintainers (3)")
  end
end
