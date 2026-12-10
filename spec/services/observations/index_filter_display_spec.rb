# frozen_string_literal: true

require "rails_helper"

RSpec.describe Observations::IndexFilterDisplay do
  let(:organization) { create(:organization, :company) }

  it "labels draft status without raw param values" do
    pills = described_class.pills(organization: organization, current_filters: { draft: "true" })
    expect(pills.map(&:label)).to eq(["Only Drafts"])
  end

  it "labels privacy levels with human names" do
    pills = described_class.pills(organization: organization, current_filters: { privacy: ["public_to_company"] })
    expect(pills.map(&:label)).to eq(["Public to Company"])
  end
end
