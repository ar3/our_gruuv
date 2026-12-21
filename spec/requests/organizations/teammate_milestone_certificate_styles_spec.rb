# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Teammate milestone certificate styles", type: :request do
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

  def certificate_path
    certificate_organization_teammate_milestone_path(organization, milestone)
  end

  def save_style_path
    save_certificate_style_organization_teammate_milestone_path(organization, milestone)
  end

  describe "GET certificate" do
    it "lets the recipient save styles and set a default" do
      sign_in_as_teammate_for_request(recipient.person, organization)
      get certificate_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include(%(data-save-url="#{save_style_path}"))
      expect(response.body).to include("Clicking a style saves it for this certificate.")
      expect(response.body).to include("Set as my default for all certificates")
      expect(response.body).not_to include("Preview only")
      style_positions = %w[classic photo minimal confetti sticker arcade trophy diploma].map { |key| response.body.index(%(data-style-key="#{key}")) }
      expect(style_positions).to all(be_present)
      expect(style_positions).to eq(style_positions.sort)
      expect(response.body).not_to include(%(data-style-key="badge"))
    end

    it "renders the card and switcher in the recipient's saved style" do
      recipient.person.update!(default_certificate_style: "sticker")
      milestone.update!(certificate_style: "trophy")
      sign_in_as_teammate_for_request(recipient.person, organization)

      get certificate_path

      expect(response.body).to include(%(data-certificate-style="trophy"))
      expect(response.body).to match(/aria-pressed="true"[^>]*data-style-key="trophy"|data-style-key="trophy"[^>]*aria-pressed="true"/)
    end

    it "gives everyone else a preview-only switcher" do
      sign_in_as_teammate_for_request(manager.person, organization)
      get certificate_path

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Preview only — only #{recipient.person.casual_name} can save a style.")
      expect(response.body).not_to include("data-save-url=\"/")
      expect(response.body).not_to include("Set as my default for all certificates")
    end

    it "falls back to Classic on the public certificate when the saved style is With photo" do
      milestone.update!(certificate_style: "photo", public_profile_published_at: 1.day.ago)

      get person_milestone_certificate_path(recipient.person, milestone)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(%(data-certificate-style="classic"))
      expect(response.body).to include("Preview only")
    end
  end

  describe "PATCH save_certificate_style" do
    it "saves the style for this milestone" do
      sign_in_as_teammate_for_request(recipient.person, organization)

      patch save_style_path, params: { style: "confetti" }, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body["message"]).to eq("Saved Confetti for this certificate.")
      expect(milestone.reload.certificate_style).to eq("confetti")
      expect(recipient.person.reload.default_certificate_style).to be_nil
    end

    it "sets the recipient's default and lets this milestone follow it" do
      milestone.update!(certificate_style: "diploma")
      sign_in_as_teammate_for_request(recipient.person, organization)

      patch save_style_path, params: { style: "arcade", default: "1" }, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body["message"]).to eq("Level Up is now your default for all certificates.")
      expect(recipient.person.reload.default_certificate_style).to eq("arcade")
      expect(milestone.reload.certificate_style).to be_nil
      expect(MilestoneCertificates::Context.resolved_style_for(milestone)).to eq("arcade")
    end

    it "redirects back to the certificate for HTML requests" do
      sign_in_as_teammate_for_request(recipient.person, organization)

      patch save_style_path, params: { style: "minimal" }

      expect(response).to redirect_to(certificate_path)
      expect(milestone.reload.certificate_style).to eq("minimal")
    end

    it "rejects the retired Badge style" do
      sign_in_as_teammate_for_request(recipient.person, organization)

      patch save_style_path, params: { style: "badge" }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "rejects unknown styles" do
      sign_in_as_teammate_for_request(recipient.person, organization)

      patch save_style_path, params: { style: "neon" }, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(milestone.reload.certificate_style).to be_nil
    end

    it "does not let anyone else save a style" do
      sign_in_as_teammate_for_request(manager.person, organization)

      patch save_style_path, params: { style: "confetti" }, as: :json

      expect(response).not_to have_http_status(:success)
      expect(milestone.reload.certificate_style).to be_nil
    end
  end
end
