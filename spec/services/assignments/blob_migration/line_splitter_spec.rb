# frozen_string_literal: true

require "rails_helper"

RSpec.describe Assignments::BlobMigration::LineSplitter do
  it "splits bullets and strips markdown markers" do
    text = <<~TEXT
      - Publish the weekly brief
      * Host standup
      ## Keep culture strong
      1. Review dashboards
    TEXT

    expect(described_class.call(text)).to eq([
      "Publish the weekly brief",
      "Host standup",
      "Keep culture strong",
      "Review dashboards"
    ])
  end
end
