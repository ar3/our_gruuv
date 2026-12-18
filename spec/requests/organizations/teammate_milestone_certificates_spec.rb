# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Teammate milestone certificates", type: :request do
  let(:organization) { create(:organization) }
  let(:recipient) { create(:teammate, :assigned_employee, organization: organization) }
  let(:manager) { create(:teammate, :assigned_employee, :employment_manager, organization: organization) }
  let(:ability) { create(:ability, company: organization, name: "Systems Thinking") }
  let!(:milestone) do
    create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 2,
                                certifying_teammate: manager, attained_at: Date.new(2026, 11, 3))
  end

  before do
    create(:employment_tenure, teammate: recipient, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: manager, company: organization, started_at: 1.year.ago, ended_at: nil)
  end

  def certificate_path(m = milestone, **params)
    certificate_organization_teammate_milestone_path(organization, m, **params)
  end

  describe "GET certificate" do
    context "as the recipient of a private milestone" do
      before { sign_in_as_teammate_for_request(recipient.person, organization) }

      it "renders the certificate with Share enabled and make-public confirmation" do
        get certificate_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Milestone Certificate")
        expect(response.body).to include("milestoneCertificatePageHelp")
        expect(response.body).to include("This certifies that")
        expect(response.body).to include(recipient.person.display_name)
        expect(response.body).to include("Systems Thinking")
        expect(response.body).to include("Milestone 2 — Advanced")
        expect(response.body).to include("Certified by")
        expect(response.body).to include("Credential ID OG-M-#{milestone.id}")
        expect(response.body).to include("Share / Add to LinkedIn")
        expect(response.body).to include("Copy Public URL")
        expect(response.body).to include("Make this certificate public first?")
        expect(response.body).to include("Make public and copy link")
        expect(response.body).to include("Make public and post on LinkedIn")
        expect(response.body).to include("Keep private")
        expect(response.body).not_to include("linkedin.com/sharing/share-offsite")
        expect(response.body).to include(organization_teammate_milestone_path(organization, milestone))
        expect(response.body).to include("company and public visibility, integrity, and history live there")
      end
    end

    context "as the recipient of a public milestone" do
      before do
        milestone.update!(public_profile_published_at: 1.day.ago)
        sign_in_as_teammate_for_request(recipient.person, organization)
      end

      it "offers LinkedIn post, LinkedIn profile fields, and copy without a confirmation" do
        get certificate_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("https://www.linkedin.com/sharing/share-offsite/?url=")
        expect(response.body).to include("https://www.linkedin.com/profile/add?")
        expect(response.body).to include("certification form")
        expect(response.body).to include("Issuing organization")
        expect(response.body).to include("milestone-certificate#copy")
        expect(response.body).not_to include("Make this certificate public first?")
      end

      it "shows a one-click ready callout after making it public from the confirmation" do
        get certificate_path(then: "copy")

        expect(response.body).to include("Your certificate is public.")
        expect(response.body).to include("One more click finishes sharing")
      end

      it "expands the LinkedIn profile fields when continuing to LinkedIn profile" do
        get certificate_path(then: "linkedin_profile")

        expect(response.body).to match(/id="milestoneCertificateLinkedinProfile"[^>]*class="[^"]*\bshow\b|class="[^"]*\bshow\b[^"]*"[^>]*id="milestoneCertificateLinkedinProfile"/)
      end
    end

    context "as a manager (not the recipient)" do
      before { sign_in_as_teammate_for_request(manager.person, organization) }

      it "disables Share and Copy Public URL with explanations while private" do
        get certificate_path

        expect(response).to have_http_status(:success)
        casual = recipient.person.casual_name
        expect(response.body).to include("Only #{casual} can share this certificate")
        expect(response.body).to include("Only #{casual} can make this certificate public")
        expect(response.body).not_to include("Make this certificate public first?")
      end

      it "lets anyone viewing copy the URL once public, but still not share" do
        milestone.update!(public_profile_published_at: 1.day.ago)
        get certificate_path

        expect(response.body).to include("milestone-certificate#copy")
        expect(response.body).to include("Only #{recipient.person.casual_name} can share this certificate")
      end
    end

    context "when a higher milestone exists" do
      let!(:higher) do
        create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 3, certifying_teammate: manager)
      end

      before { sign_in_as_teammate_for_request(recipient.person, organization) }

      it "shows a banner linking to the higher certificate and its details" do
        get certificate_path

        expect(response.body).to include("has since earned")
        expect(response.body).to include(certificate_path(higher))
        expect(response.body).to include(organization_teammate_milestone_path(organization, higher))
        expect(response.body).to include("Also earned in Systems Thinking")
      end

      it "does not show the banner on the highest milestone" do
        get certificate_path(higher)

        expect(response.body).not_to include("has since earned")
        expect(response.body).to include("Also earned in Systems Thinking")
      end
    end
  end

  describe "PATCH publish_to_public_profile from the certificate" do
    before { sign_in_as_teammate_for_request(recipient.person, organization) }

    it "makes the milestone public and returns to the certificate ready to share" do
      patch publish_to_public_profile_organization_teammate_milestone_path(organization, milestone),
            params: { return_to: "certificate", then: "linkedin_post" }

      expect(milestone.reload.public_profile_published?).to eq(true)
      expect(response).to redirect_to(certificate_path(then: "linkedin_post"))
      follow_redirect!
      expect(response.body).to include("Post on LinkedIn")
      expect(response.body).to include("Your certificate is public.")
    end
  end

  describe "PATCH unpublish_from_public_profile" do
    before { milestone.update!(public_profile_published_at: 1.day.ago) }

    it "lets the recipient make the milestone private" do
      sign_in_as_teammate_for_request(recipient.person, organization)
      patch unpublish_from_public_profile_organization_teammate_milestone_path(organization, milestone)

      expect(milestone.reload.public_profile_published?).to eq(false)
      expect(response).to redirect_to(organization_teammate_milestone_path(organization, milestone))
    end

    it "does not let a manager make it private" do
      sign_in_as_teammate_for_request(manager.person, organization)
      patch unpublish_from_public_profile_organization_teammate_milestone_path(organization, milestone)

      expect(milestone.reload.public_profile_published?).to eq(true)
    end
  end

  describe "certificate details and styles" do
    before do
      milestone.update!(certification_note: "Led the incident review end to end")
      ability.update!(description: "Sees how the parts of a system affect each other.")
    end

    it "shows the style switcher, agreement, notes, descriptions, and public ability link internally" do
      sign_in_as_teammate_for_request(recipient.person, organization)
      get certificate_path

      expect(response.body).to include("View details & styles")
      expect(response.body).to include("milestoneCertificateDetails")
      expect(response.body).to include("Certificate style")
      MilestoneCertificates::Context::STYLES.each do |style|
        expect(response.body).to include(%(data-style-key="#{style.key}"))
      end
      expect(response.body).to include("milestone-certificate__photo")
      expect(response.body).to include("What was certified")
      expect(response.body).to include("hereby certify that")
      expect(response.body).to include("Led the incident review end to end")
      expect(response.body).to include("Sees how the parts of a system affect each other.")
      expect(response.body).to include(organization_public_maap_ability_path(organization, ability))
      expect(response.body).not_to include("What Milestone 2 in Systems Thinking means</summary>")
    end

    it "keeps notes and the photo off the public certificate" do
      milestone.update!(public_profile_published_at: 1.day.ago)
      get person_milestone_certificate_path(recipient.person, milestone)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Certificate style")
      expect(response.body).to include("hereby certify that")
      expect(response.body).to include(organization_public_maap_ability_path(organization, ability))
      expect(response.body).not_to include("Led the incident review end to end")
      expect(response.body).not_to include("milestone-certificate__photo")
      expect(response.body).to include("Photos only appear on #{recipient.person.casual_name}&#39;s internal certificate")
    end
  end

  describe "GET milestone details for a co-signed award" do
    let(:cosigner) { create(:teammate, :assigned_employee, organization: organization) }

    it "lists co-sign facts with a link instead of a banner, and previews the certificate" do
      create(:employment_tenure, teammate: cosigner, company: organization, started_at: 1.year.ago, ended_at: nil)
      award = MilestoneAwards::CreateService.call(
        teammate: recipient, ability: ability, official_level: 3, certifying_teammate: manager,
        created_by_person: manager.person, organization: organization, source: :normal,
        awarder_typed_name: manager.person.all_names_display_name, skip_cosign: false,
        cosign_invitee_ids: [cosigner.id], privacy_level: "private"
      ).value
      MilestoneAwards::CosignService.call(
        milestone_award: award, cosigning_teammate: cosigner,
        typed_name: cosigner.person.all_names_display_name, reason: "Saw it on three projects"
      )
      awarded = award.reload.primary_teammate_milestone

      sign_in_as_teammate_for_request(recipient.person, organization)
      get organization_teammate_milestone_path(organization, awarded)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Co-signed By:")
      expect(response.body).to include(cosigner.person.display_name)
      expect(response.body).to include("Co-sign Note:")
      expect(response.body).to include("Saw it on three projects")
      expect(response.body).to include("Co-sign details")
      expect(response.body).not_to include("alert alert-success")
      expect(response.body).to include("Shareable on LinkedIn under Licenses & certifications.")
      expect(response.body).to include(certificate_path(awarded))
    end
  end

  describe "GET milestone details" do
    it "links to the certificate, offers Make private, and lists other milestones" do
      milestone.update!(public_profile_published_at: 1.day.ago)
      other = create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 1, certifying_teammate: manager)
      sign_in_as_teammate_for_request(recipient.person, organization)

      get organization_teammate_milestone_path(organization, milestone)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Milestone Details")
      expect(response.body).to include("View certificate")
      expect(response.body).to include(certificate_path)
      expect(response.body).to include("Make private")
      expect(response.body).to include("Public certificate")
      expect(response.body).to include("Other Milestones for this Ability")
      expect(response.body).to include(organization_teammate_milestone_path(organization, other))
    end
  end
end
