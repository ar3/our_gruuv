# frozen_string_literal: true

require "rails_helper"

RSpec.describe AgentTools::Registry do
  it "exposes stable write tool names" do
    expect(described_class.write_tool?("create_draft_observation")).to be(true)
    expect(described_class.write_tool?("create_draft_goal")).to be(true)
    expect(described_class.write_tool?("create_draft_clarity_document")).to be(true)
    expect(described_class.write_tool?("update_clarity_document_draft")).to be(true)
    expect(described_class.write_tool?("add_clarity_document_link")).to be(true)
    expect(described_class.write_tool?("create_clarity_album")).to be(true)
    expect(described_class.write_tool?("file_clarity_document")).to be(true)
    expect(described_class.write_tool?("archive_clarity_document")).to be(true)
    expect(described_class.write_tool?("list_clarity_documents")).to be(false)
    expect(described_class.write_tool?("find_clarity_document_matches")).to be(false)
    expect(described_class.write_tool?("list_clarity_albums")).to be(false)
    expect(described_class.write_tool?("start_goal")).to be(true)
    expect(described_class.write_tool?("propose_goal_update")).to be(true)
    expect(described_class.write_tool?("confirm_goal_change")).to be(true)
    expect(described_class.write_tool?("set_current_week_goal_confidence")).to be(true)
    expect(described_class.write_tool?("list_teammates")).to be(false)
    expect(described_class.write_tool?("list_milestone_award_destinations")).to be(false)
  end

  it "documents the milestone award ranking on MCP-facing tools" do
    %w[
      list_teammates
      search_organization
      list_sitemap
      get_ability
    ].each do |name|
      description = described_class.description_for(name)
      expect(description).to include("award")
      expect(description).to include("list_milestone_award_destinations")
    end

    destinations = described_class.description_for("list_milestone_award_destinations")
    expect(destinations).to include("award")
    expect(destinations).to include("Bulk award")
    expect(destinations).to include("calibration_path")
    expect(described_class.input_schema_for("list_milestone_award_destinations")[:required]).to eq(["query"])
  end

  it "keeps archive_clarity_document out of Ask OG write tool schemas" do
    expect(described_class.write_tool_schemas.keys).not_to include("archive_clarity_document")
  end

  it "raises for unknown tools" do
    expect { described_class.fetch("not_a_tool") }.to raise_error(AgentTools::UnknownTool)
  end

  it "exposes JSON input schemas for every registered tool" do
    described_class.tool_names.each do |name|
      expect(described_class.input_schema_for(name)).to be_a(Hash)
      expect(described_class.description_for(name)).to be_present
    end
  end
end
