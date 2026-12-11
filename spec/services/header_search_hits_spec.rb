# frozen_string_literal: true

require "rails_helper"

RSpec.describe HeaderSearchHits do
  let(:organization) { create(:organization, :company) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: true) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
  end

  it "returns at most three mixed hits with type and url" do
    create(:ability, company: organization, name: "HeaderSearchAlpha", created_by: person, updated_by: person)
    PgSearch::Multisearch.rebuild(Ability)

    payload = described_class.call(query: "HeaderSearchAlpha", organization: organization, teammate: teammate)
    expect(payload[:hits].size).to be <= 3
    expect(payload[:hits].first[:title]).to eq("HeaderSearchAlpha")
    expect(payload[:hits].first[:type]).to eq("Ability")
    expect(payload[:hits].first[:url]).to be_present
    expect(payload[:hits].first[:title_html]).to include("search-hit-mark")
  end
end
