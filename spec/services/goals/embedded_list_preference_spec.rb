# frozen_string_literal: true

require "rails_helper"

RSpec.describe Goals::EmbeddedListPreference do
  let(:person) { create(:person) }
  let(:team) { create(:team) }
  let(:service) { described_class.new(person: person) }

  describe "#resolve" do
    it "falls back to system defaults" do
      resolved = service.resolve(surface: :team, object: team)

      expect(resolved.view).to eq("confidence_hierarchy")
      expect(resolved.spotlight).to eq("confidence_overview")
      expect(resolved.source).to eq(:system)
    end

    it "prefers all-lists default over system" do
      service.save_all_lists!(view: "spreadsheet", spotlight: "none")

      resolved = service.resolve(surface: :team, object: team)

      expect(resolved.view).to eq("spreadsheet")
      expect(resolved.spotlight).to eq("none")
      expect(resolved.source).to eq(:all)
      expect(resolved.matches_all_lists?).to eq(true)
    end

    it "prefers object default over all-lists" do
      service.save_all_lists!(view: "spreadsheet", spotlight: "none")
      service.save_object!(surface: :team, object: team, view: "table", spotlight: "goals_overview")

      resolved = service.resolve(surface: :team, object: team)

      expect(resolved.view).to eq("table")
      expect(resolved.spotlight).to eq("goals_overview")
      expect(resolved.source).to eq(:object)
      expect(resolved.matches_object?).to eq(true)
      expect(resolved.matches_all_lists?).to eq(false)
    end

    it "lets url params win without treating them as saved defaults" do
      service.save_object!(surface: :team, object: team, view: "table", spotlight: "goals_overview")

      resolved = service.resolve(
        surface: :team,
        object: team,
        view_param: "spreadsheet",
        spotlight_param: "track_status"
      )

      expect(resolved.view).to eq("spreadsheet")
      expect(resolved.spotlight).to eq("track_status")
      expect(resolved.source).to eq(:url)
      expect(resolved.matches_object?).to eq(false)
      expect(resolved.matches_all_lists?).to eq(false)
    end
  end

  describe "#resolve_index" do
    it "uses all-lists defaults when no url params" do
      service.save_all_lists!(view: "spreadsheet", spotlight: "none")

      resolved = service.resolve_index

      expect(resolved.view).to eq("spreadsheet")
      expect(resolved.spotlight).to eq("none")
      expect(resolved.source).to eq(:all)
    end

    it "lets url params win for the request" do
      service.save_all_lists!(view: "spreadsheet", spotlight: "none")

      resolved = service.resolve_index(view_param: "table", spotlight_param: "goals_overview")

      expect(resolved.view).to eq("table")
      expect(resolved.spotlight).to eq("goals_overview")
      expect(resolved.source).to eq(:url)
      expect(resolved.matches_all_lists?).to eq(false)
    end
  end
end
