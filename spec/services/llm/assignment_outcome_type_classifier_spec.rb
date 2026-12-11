# frozen_string_literal: true

require "rails_helper"

RSpec.describe Llm::AssignmentOutcomeTypeClassifier do
  let(:organization) { create(:organization, :company) }

  def stub_client_content(json)
    result = instance_double(Llm::Client::Result, content: json)
    allow(Llm::Client).to receive(:call).and_return(result)
  end

  around do |example|
    Thread.current[:assignment_outcome_type_classifier_live] = true
    example.run
  ensure
    Thread.current[:assignment_outcome_type_classifier_live] = nil
  end

  it "maps classified lines to allowed types" do
    stub_client_content({
      outcomes: [
        { description: "Ship 12 releases per quarter", outcome_type: "quantitative" },
        { description: "Team agrees: We communicate clearly", outcome_type: "sentiment" },
        { description: "Publish the weekly customer brief", outcome_type: "activity_or_output" }
      ]
    }.to_json)

    mapped = described_class.call(
      descriptions: [
        "Ship 12 releases per quarter",
        "Team agrees: We communicate clearly",
        "Publish the weekly customer brief"
      ],
      organization_id: organization.id
    )

    expect(mapped["Ship 12 releases per quarter"]).to eq("quantitative")
    expect(mapped["Team agrees: We communicate clearly"]).to eq("sentiment")
    expect(mapped["Publish the weekly customer brief"]).to eq("activity_or_output")
    expect(Llm::Client).to have_received(:call).with(hash_including(
      purpose: "assignment_outcome_type_default",
      model_id: described_class.default_model_id
    ))
  end

  it "ignores unknown types from the model" do
    stub_client_content({
      outcomes: [{ description: "Do a thing", outcome_type: "task" }]
    }.to_json)

    expect(described_class.call(descriptions: ["Do a thing"], organization_id: organization.id)).to eq({})
  end

  it "falls back to an empty map when the client fails" do
    allow(Llm::Client).to receive(:call).and_raise(StandardError, "offline")

    expect(described_class.call(descriptions: ["Ship weekly"], organization_id: organization.id)).to eq({})
  end
end
