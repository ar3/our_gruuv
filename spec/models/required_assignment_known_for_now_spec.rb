# frozen_string_literal: true

require "rails_helper"

RSpec.describe RequiredAssignmentKnownForNow, type: :model do
  it "defaults the revisit date to 90 days from today" do
    expect(described_class.default_revisit_on).to eq(Date.current + 90.days)
  end

  it "rejects a revisit date before today on create" do
    record = build(:required_assignment_known_for_now, revisit_on: Date.current - 1.day)

    expect(record).not_to be_valid
    expect(record.errors[:revisit_on]).to include("must be today or later")
  end
end
