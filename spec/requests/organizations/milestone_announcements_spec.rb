# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Milestone announcements", type: :request do
  let(:organization) { create(:organization, :with_slack_config) }
  let(:recipient) { create(:teammate, :assigned_employee, organization: organization) }
  let(:certifier) { create(:teammate, :assigned_employee, organization: organization) }
  let(:bystander) { create(:teammate, :assigned_employee, organization: organization) }
  let(:ability) { create(:ability, company: organization, name: "Systems Thinking") }
  let!(:milestone) do
    create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 2,
                                certifying_teammate: certifier, attained_at: Date.new(2026, 11, 3),
                                published_at: Time.current, published_by_teammate: certifier)
  end

  before do
    [recipient, certifier, bystander].each do |t|
      create(:employment_tenure, teammate: t, company: organization, started_at: 1.year.ago, ended_at: nil)
    end
  end

  def details_path(m = milestone)
    organization_teammate_milestone_path(organization, m)
  end

  describe "GET Milestone Details" do
    context "as the certifier of a silent milestone" do
      before { sign_in_as_teammate_for_request(certifier.person, organization) }

      it "lists the four ways with enabled actions and a Silent badge" do
        create(:teammate_identity, teammate: recipient, provider: "slack", uid: "URECIPIENT")
        channel = create(:third_party_object, :slack_channel, organization: organization, third_party_id: "CHALL")
        organization.milestone_attainment_hall_channel_id = channel.third_party_id

        get details_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("milestone-announcements")
        expect(response.body).to include("Let #{recipient.person.casual_name} know")
        expect(response.body).to include("Silent")
        expect(response.body).to include(notify_recipient_organization_teammate_milestone_path(organization, milestone))
        expect(response.body).to include(mark_told_in_person_organization_teammate_milestone_path(organization, milestone))
        expect(response.body).to include(start_announcing_observation_organization_teammate_milestone_path(organization, milestone))
        expect(response.body).to include(post_to_hall_organization_teammate_milestone_path(organization, milestone))
      end

      it "disables Notify and Post to Hall with reasons when Slack or the Hall is not set up" do
        get details_path

        expect(response.body).to include("#{recipient.person.casual_name} has not connected Slack")
        expect(response.body).to include("No Milestone Attainment Hall channel is set up in Slack settings")
        expect(response.body).not_to include(notify_recipient_organization_teammate_milestone_path(organization, milestone))
      end

      it "asks to publish to the company before posting a private milestone to the Hall" do
        milestone.update!(published_at: nil, published_by_teammate: nil)
        channel = create(:third_party_object, :slack_channel, organization: organization, third_party_id: "CHALL")
        organization.milestone_attainment_hall_channel_id = channel.third_party_id

        get details_path

        expect(response.body).to include("milestoneHallPublishModal")
        expect(response.body).to include("Publish to company and post")
        expect(response.body).to include("Keep private")
      end

      it "shows who told them in person and the Announced badge" do
        milestone.update!(told_in_person_at: Time.zone.local(2026, 12, 1), told_in_person_by_teammate: certifier)

        get details_path

        expect(response.body).to include("Announced")
        expect(response.body).to include("Told by #{certifier.person.display_name} on December 01, 2026")
      end
    end

    context "on a lower milestone" do
      let!(:higher) do
        create(:teammate_milestone, teammate: recipient, ability: ability, milestone_level: 3,
                                    certifying_teammate: certifier, attained_at: Date.new(2026, 12, 1),
                                    published_at: Time.current)
      end

      before { sign_in_as_teammate_for_request(certifier.person, organization) }

      it "points to the higher milestone as the one that needs announcing" do
        get details_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Milestone 3 is the one that needs announcing")
        expect(response.body).to include(details_path(higher))
      end
    end

    context "as a teammate who is not the certifier or their manager" do
      before { sign_in_as_teammate_for_request(bystander.person, organization) }

      it "shows the panel with disabled actions" do
        get details_path

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Only #{certifier.person.casual_name} or their managers can do this")
        expect(response.body).not_to include(mark_told_in_person_organization_teammate_milestone_path(organization, milestone))
      end
    end
  end

  describe "announcement actions" do
    before { sign_in_as_teammate_for_request(certifier.person, organization) }

    it "notifies the recipient by Slack DM" do
      create(:teammate_identity, teammate: recipient, provider: "slack", uid: "URECIPIENT")
      allow_any_instance_of(SlackService).to receive(:post_message) do |_svc, id|
        Notification.find(id).update!(status: "sent_successfully", message_id: "1.0")
        { success: true, message_id: "1.0" }
      end

      post notify_recipient_organization_teammate_milestone_path(organization, milestone)

      expect(response).to redirect_to(organization_teammate_milestone_path(organization, milestone, anchor: "milestone-announcements"))
      expect(milestone.reload.recipient_dm_notification).to be_present
    end

    it "marks the milestone as told in person" do
      patch mark_told_in_person_organization_teammate_milestone_path(organization, milestone)

      expect(response).to redirect_to(organization_teammate_milestone_path(organization, milestone, anchor: "milestone-announcements"))
      expect(milestone.reload.told_in_person_by_teammate).to eq(certifier)
    end

    it "starts an observation tied to the milestone's moment, creating it when missing" do
      expect {
        post start_announcing_observation_organization_teammate_milestone_path(organization, milestone)
      }.to change(ObservableMoment, :count).by(1)

      moment = milestone.reload.observable_moment
      expect(moment.moment_type).to eq("ability_milestone")
      expect(response).to redirect_to(new_organization_observation_path(organization, observable_moment_id: moment.id))
    end

    it "posts a private milestone to the Hall after publishing it to the company" do
      milestone.update!(published_at: nil, published_by_teammate: nil)
      channel = create(:third_party_object, :slack_channel, organization: organization, third_party_id: "CHALL")
      organization.milestone_attainment_hall_channel_id = channel.third_party_id
      allow_any_instance_of(SlackService).to receive(:post_message) do |_svc, id|
        Notification.find(id).update!(status: "sent_successfully", message_id: "1.0")
        { success: true, message_id: "1.0" }
      end

      post post_to_hall_organization_teammate_milestone_path(organization, milestone, publish_to_company: 1)

      milestone.reload
      expect(milestone).to be_published
      expect(milestone.hall_post_notification).to be_present
      expect(flash[:notice]).to eq("Posted to the Milestone Attainment Hall.")
    end

    it "does not let a bystander mark it as told in person" do
      sign_in_as_teammate_for_request(bystander.person, organization)

      patch mark_told_in_person_organization_teammate_milestone_path(organization, milestone)

      expect(milestone.reload.told_in_person_at).to be_nil
    end
  end

  describe "Get Shit Done Silent Milestones" do
    before { sign_in_as_teammate_for_request(certifier.person, organization) }

    it "lists the certifier's silent milestones with select-all and the bulk action" do
      get organization_get_shit_done_path(organization)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Silent Milestones")
      expect(response.body).to include("silentMilestonesSection")
      expect(response.body).to include(recipient.person.display_name)
      expect(response.body).to include("Systems Thinking")
      expect(response.body).to include("Select all")
      expect(response.body).to include("Mark as told in person")
      expect(response.body).to include(bulk_mark_told_in_person_organization_teammate_milestones_path(organization))
    end

    it "bulk marks selected milestones as told in person" do
      other_ability = create(:ability, company: organization, name: "Facilitation")
      other = create(:teammate_milestone, teammate: recipient, ability: other_ability, milestone_level: 1,
                                          certifying_teammate: certifier, attained_at: Date.current)

      post bulk_mark_told_in_person_organization_teammate_milestones_path(organization),
           params: { teammate_milestone_ids: [milestone.id, other.id] }

      expect(response).to redirect_to(organization_get_shit_done_path(organization, open: "silentMilestonesSection"))
      expect(flash[:notice]).to eq("Marked 2 milestones as told in person.")
      expect(milestone.reload).to be_told_in_person
      expect(other.reload).to be_told_in_person
    end

    it "skips milestones the viewer cannot announce" do
      someone_elses = create(:teammate_milestone, teammate: recipient, ability: create(:ability, company: organization),
                                                  milestone_level: 1, certifying_teammate: bystander, attained_at: Date.current)

      post bulk_mark_told_in_person_organization_teammate_milestones_path(organization),
           params: { teammate_milestone_ids: [someone_elses.id] }

      expect(flash[:notice]).to eq("No milestones were marked.")
      expect(someone_elses.reload).not_to be_told_in_person
    end
  end
end
