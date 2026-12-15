# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Organizations::ClarityLibraryHealth", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:person_teammate) { create(:teammate, :unassigned_employee, person: person, organization: organization) }

  before { sign_in_as_teammate_for_request(person, organization) }

  it "renders Clarity Library Health with object-lens chrome and status counts" do
    create(:document, :with_text_block,
           organization: organization,
           owner: person_teammate,
           title: "Fresh How-to",
           kind: "how_to",
           verified_at: Time.current)

    get organization_clarity_library_health_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("#{organization.name} Library Health")
    expect(response.body).to include("Health")
    expect(response.body).to include("clarityLibraryHealthPageHelp")
    expect(response.body).to include("Fresh How-to")
    expect(response.body).to include("Healthy")
    expect(response.body).to include("Used day to day")
  end

  it "shows album document counts for viewable docs" do
    album = create(:clarity_album, organization: organization, name: "Health Album")
    document = create(:document, :with_text_block, organization: organization, owner: person_teammate, title: "Album Health Doc")
    album.clarity_album_documents.create!(document: document)

    get organization_clarity_library_health_path(organization)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Albums by document count")
    expect(response.body).to include("Health Album")
  end
end
