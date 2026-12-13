# frozen_string_literal: true

require "rails_helper"

RSpec.describe Llm::AssignmentBlobLineClassifier do
  let(:organization) { create(:organization, :company) }

  def stub_client_content(json)
    result = instance_double(Llm::Client::Result, content: json)
    allow(Llm::Client).to receive(:call).and_return(result)
  end

  around do |example|
    Thread.current[:assignment_blob_line_classifier_live] = true
    example.run
  ensure
    Thread.current[:assignment_blob_line_classifier_live] = nil
  end

  it "maps lines to activity_or_output or leftover" do
    stub_client_content({
      lines: [
        { line: "Publish the weekly brief", disposition: "activity_or_output" },
        { line: "We believe in kindness", disposition: "leftover" }
      ]
    }.to_json)

    mapped = described_class.call(
      lines: ["Publish the weekly brief", "We believe in kindness"],
      organization_id: organization.id
    )

    expect(mapped["Publish the weekly brief"]).to eq("activity_or_output")
    expect(mapped["We believe in kindness"]).to eq("leftover")
    expect(Llm::Client).to have_received(:call).with(hash_including(
      purpose: "assignment_blob_line_disposition",
      model_id: described_class.default_model_id
    ))
  end

  it "falls back to heuristics when the model omits a line" do
    stub_client_content({ lines: [] }.to_json)

    mapped = described_class.call(
      lines: ["Publish the weekly brief", "We believe in kindness"],
      organization_id: organization.id
    )

    expect(mapped["Publish the weekly brief"]).to eq("activity_or_output")
    expect(mapped["We believe in kindness"]).to eq("leftover")
  end

  it "uses heuristic disposition helpers" do
    expect(described_class.heuristic_disposition("Publish the weekly brief")).to eq("activity_or_output")
    expect(described_class.heuristic_disposition("We believe in kindness")).to eq("leftover")
  end
end
