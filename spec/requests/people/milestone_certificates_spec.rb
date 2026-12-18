# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Public milestone certificates", type: :request do
  let(:organization) { create(:organization) }
  let(:recipient) { create(:teammate, :assigned_employee, organization: organization) }
  let(:manager) { create(:teammate, :assigned_employee, :employment_manager, organization: organization) }
  let(:ability) { create(:ability, company: organization, name: "Systems Thinking") }
  let(:person) { recipient.person }
  let!(:milestone) do
    create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 2,
                                certifying_teammate: manager, public_profile_published_at: 1.day.ago)
  end

  before do
    create(:employment_tenure, teammate: recipient, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: manager, company: organization, started_at: 1.year.ago, ended_at: nil)
  end

  it "renders a public certificate without signing in, with share preview tags" do
    get person_milestone_certificate_path(person, milestone)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Milestone Certificate")
    expect(response.body).to include(person.display_name)
    expect(response.body).to include("Milestone 2 — Advanced")
    expect(response.body).to include('property="og:title"')
    expect(response.body).to include(person_milestone_certificate_url(person, milestone))
    expect(response.body).to include("milestone-certificate#copy")
    expect(response.body).to include("Only #{person.casual_name} can share this certificate")
    expect(response.body).to include(public_person_path(person))
    expect(response.body).not_to include(organization_teammate_milestone_path(organization, milestone))
  end

  it "returns not found for a private certificate when signed out" do
    milestone.update!(public_profile_published_at: nil)

    get person_milestone_certificate_path(person, milestone)

    expect(response).to have_http_status(:not_found)
  end

  it "sends a teammate who can see a private certificate to the internal certificate" do
    milestone.update!(public_profile_published_at: nil)
    sign_in_as_teammate_for_request(person, organization)

    get person_milestone_certificate_path(person, milestone)

    expect(response).to redirect_to(certificate_organization_teammate_milestone_path(organization, milestone))
  end

  it "lets the signed-in recipient share and links Milestone details" do
    sign_in_as_teammate_for_request(person, organization)

    get person_milestone_certificate_path(person, milestone)

    expect(response.body).to include("https://www.linkedin.com/sharing/share-offsite/?url=")
    expect(response.body).to include(organization_teammate_milestone_path(organization, milestone))
  end

  context "with other milestones for the same ability" do
    let!(:lower_public) do
      create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 1,
                                  certifying_teammate: manager, public_profile_published_at: 1.day.ago)
    end
    let!(:higher_private) do
      create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 3, certifying_teammate: manager)
    end

    it "lists only public siblings and shows an unlinked banner for a private higher milestone" do
      get person_milestone_certificate_path(person, milestone)

      expect(response.body).to include("Also earned in Systems Thinking")
      expect(response.body).to include(person_milestone_certificate_path(person, lower_public))
      expect(response.body).not_to include(person_milestone_certificate_path(person, higher_private))
      expect(response.body).to include("has since earned")
      expect(response.body).not_to include(organization_teammate_milestone_path(organization, higher_private))
    end

    it "links the higher milestone details for a signed-in teammate who can see it" do
      sign_in_as_teammate_for_request(manager.person, organization)

      get person_milestone_certificate_path(person, milestone)

      expect(response.body).to include("has since earned")
      expect(response.body).to include(organization_teammate_milestone_path(organization, higher_private))
    end

    it "links the higher public certificate when it is public" do
      higher_private.update!(public_profile_published_at: 1.day.ago)

      get person_milestone_certificate_path(person, milestone)

      expect(response.body).to include("View the Milestone 3 certificate")
      expect(response.body).to include(person_milestone_certificate_path(person, higher_private))
    end
  end

  it "links each public profile milestone to its certificate" do
    get public_person_path(person)

    expect(response).to have_http_status(:success)
    expect(response.body).to include(person_milestone_certificate_path(person, milestone))
  end
end
