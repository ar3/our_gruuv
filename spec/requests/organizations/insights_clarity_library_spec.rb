# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::Insights Clarity Library", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:person_teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }

  before { sign_in_as_teammate_for_request(person, organization) }

  it "renders Insights: Clarity Library with charts and object-lens chrome" do
    create(:document, :with_text_block,
           organization: organization,
           owner: person_teammate,
           title: "Insight Doc",
           kind: "playbook")

    get organization_insights_clarity_library_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Insights: #{organization.name} Library")
    expect(response.body).to include("clarityLibraryInsightsPageHelp")
    expect(response.body).to include("Current distribution by kind category")
    expect(response.body).to include("Status mix over time")
    expect(response.body).to include("Switch object")
  end

  it "shows album distribution counts" do
    album = create(:clarity_album, organization: organization, name: "Insight Album")
    document = create(:document, :with_text_block, organization: organization, owner: person_teammate)
    album.clarity_album_documents.create!(document: document)

    get organization_insights_clarity_library_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Current distribution by album")
    expect(response.body).to include("Insight Album")
  end
end
