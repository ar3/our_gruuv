# frozen_string_literal: true

require "rails_helper"

RSpec.describe LinkedWork::SlackSnapshot do
  it "treats an archived item as done when there is no status column" do
    snapshot = described_class.from_item(
      { "id" => "Rec1", "list_id" => "F1", "archived" => true, "fields" => [{ "key" => "Title", "text" => "Old row" }] },
      list: { "id" => "F1", "title" => "Launch List" },
      team_id: "T1"
    )

    expect(snapshot[:completed]).to be true
    expect(snapshot[:title]).to eq("Old row")
  end

  it "uses a status column when present" do
    snapshot = described_class.from_item(
      { "id" => "Rec1", "list_id" => "F1", "fields" => [{ "key" => "Title", "text" => "Ship" }, { "key" => "Status", "text" => "Done" }] },
      list: { "id" => "F1" },
      team_id: "T1"
    )

    expect(snapshot[:completed]).to be true
  end
end
