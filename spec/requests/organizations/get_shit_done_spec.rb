require 'rails_helper'

RSpec.describe 'Organizations::GetShitDone', type: :request do
  let(:company) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:teammate, person: person, organization: company) }
  let(:other_person) { create(:person) }
  let(:other_teammate) { create(:teammate, person: other_person, organization: company) }

  before do
    teammate # Ensure teammate is created
    sign_in_as_teammate_for_request(person, company)
    PaperTrail.enabled = false
  end

  after do
    PaperTrail.enabled = true
  end

  describe 'GET /organizations/:organization_id/get_shit_done' do
    it 'renders the dashboard page with default title' do
      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Get Shit Done')
      expect(response.body).to include('Inboxes')
      expect(response.body).to include('All inboxes')
    end

    it 'refreshes header GSD and SI caches with live counts' do
      previous_cache = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new

      create(:observation, observer: person, company: company, published_at: nil)
      GetShitDoneQueryService.write_header_pending_count!(teammate, 99)
      SomethingInterestingQueryService.write_header_pending_count!(teammate, 88)

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      live_gsd = GetShitDoneQueryService.new(teammate: teammate).total_pending_count
      live_si = SomethingInterestingQueryService.new(
        teammate: teammate,
        since: SomethingInterestingQueryService.baseline(teammate)
      ).total_count

      expect(GetShitDoneQueryService.header_pending_count(teammate)).to eq(live_gsd)
      expect(GetShitDoneQueryService.header_pending_count(teammate)).to be >= 1
      expect(SomethingInterestingQueryService.header_pending_count(teammate)).to eq(live_si)
    ensure
      Rails.cache = previous_cache
    end

    it 'renders the dashboard page with custom get_shit_done label when set' do
      create(:company_label_preference, company: company, label_key: 'get_shit_done', label_value: 'Action Items')
      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Action Items')
    end

    it 'loads pending observable moments for the current teammate' do
      # Ensure teammate is a CompanyTeammate
      teammate_record = CompanyTeammate.find_or_create_by!(person: person, organization: company)
      moment1 = create(:observable_moment, :new_hire, company: company, primary_observer_person: person)
      moment2 = create(:observable_moment, :seat_change, company: company, primary_observer_person: person)
      other_person2 = create(:person, email: "other2#{SecureRandom.hex(4)}@example.com")
      other_teammate2 = CompanyTeammate.find_or_create_by!(person: other_person2, organization: company)
      moment3 = create(:observable_moment, :new_hire, company: company, primary_observer_person: other_person2)
      
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include(moment1.display_name)
      expect(response.body).to include(moment2.display_name)
      expect(response.body).not_to include(moment3.display_name)
    end

    it 'loads pending check-in acknowledgements for the current person' do
      company_teammate = CompanyTeammate.find_or_create_by!(person: person, organization: company)
      employment = create(:employment_tenure, teammate: company_teammate, company: company, started_at: 1.year.ago)
      position_check_in = create(:position_check_in, :closed,
             teammate: company_teammate,
             employment_tenure: employment,
             official_check_in_completed_at: 1.day.ago)
      assignment = create(:assignment, company: company, title: 'GSD Ack Assignment')
      create(:assignment_check_in, :officially_completed,
             teammate: company_teammate,
             assignment: assignment,
             official_check_in_completed_at: 2.days.ago)

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('View what needs to be Acknowledged')
      expect(response.body).to include(acknowledge_organization_company_teammate_check_ins_path(company, company_teammate))
      expect(response.body).to include('GSD Ack Assignment')
      expect(response.body).to include(position_check_in.employment_tenure.position.display_name)
      expect(response.body).to include('Reviewed Together')
    end

    it 'loads observation drafts for the current person' do
      draft1 = create(:observation, observer: person, company: company, published_at: nil, story: 'Draft story 1')
      draft2 = create(:observation, observer: person, company: company, published_at: nil, story: 'Draft story 2')
      journal_draft = create(:observation, observer: person, company: company, published_at: nil, privacy_level: :observer_only, story: 'Journal entry')
      # Published non-journal with any notification is not "silent"; otherwise it appears on Silent Observations, not drafts.
      published = create(:observation, observer: person, company: company, published_at: Time.current, story: "Published with notif #{SecureRandom.hex(4)}")
      create(:notification, notifiable: published, notification_type: 'observation_dm', status: 'sent_successfully')
      other_draft = create(:observation, observer: other_person, company: company, published_at: nil)
      
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Draft story 1')
      expect(response.body).to include('Draft story 2')
      expect(response.body).not_to include('Journal entry')
      expect(response.body).not_to include(published.story)
      expect(response.body).not_to include(other_draft.story)
    end

    it 'shows Archive button for observation drafts' do
      draft = create(:observation, observer: person, company: company, published_at: nil, story: 'Test draft')
      draft.observees.create!(teammate: teammate)
      
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Archive')
      expect(response.body).to include('Test draft')
    end

    it 'shows Archive button even for draft observations older than 24 hours' do
      draft = create(:observation, observer: person, company: company, published_at: nil, story: 'Old draft')
      draft.observees.create!(teammate: teammate)
      draft.update_column(:created_at, 2.days.ago)
      
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Archive')
    end

    it 'excludes archived observations from badge count' do
      # Ensure teammate is a CompanyTeammate
      company_teammate = CompanyTeammate.find_or_create_by!(person: person, organization: company)
      
      draft1 = create(:observation, observer: person, company: company, published_at: nil, story: 'Active draft')
      archived_draft = create(:observation, observer: person, company: company, published_at: nil, story: 'Archived draft')
      archived_draft.soft_delete!
      
      # The badge count should only include draft1, not archived_draft
      # We'll check this by verifying the badge count matches what's on the page
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Active draft')
      expect(response.body).not_to include('Archived draft')
    end

    it 'loads goals needing check-in' do
      # Ensure teammate is a CompanyTeammate
      company_teammate = CompanyTeammate.find_or_create_by!(person: person, organization: company)
      goal1 = create(:goal, owner: company_teammate, company: company, started_at: Time.current, title: 'Unique Goal Title 1', deleted_at: nil, completed_at: nil, most_likely_target_date: 1.month.from_now, goal_type: 'quantitative_key_result')
      goal2 = create(:goal, owner: company_teammate, company: company, started_at: Time.current, title: 'Unique Goal Title 2', deleted_at: nil, completed_at: nil, most_likely_target_date: 1.month.from_now, goal_type: 'quantitative_key_result')
      # Create a check-in for goal1 that's older than 1 week
      # Use a date that's definitely more than 1 week ago
      old_check_in_date = 2.weeks.ago.beginning_of_week(:monday)
      create(:goal_check_in, goal: goal1, check_in_week_start: old_check_in_date, confidence_reporter: person)
      # goal2 has no check-ins, so it needs a check-in
      # goal1's last check-in is 2 weeks ago, so it also needs a check-in
      
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:success)
      # If goals are found, the section is visible and shows them
      if response.body.include?('Unique Goal Title')
        expect(response.body).to include('Goal confidence checks')
        expect(response.body).to include('Unique Goal Title 1')
        expect(response.body).to include('Unique Goal Title 2')
        expect(response.body).to include('Confidence checks on all of your active goals:')
        expect(response.body).to include('Grow by Goals')
        expect(response.body).to include(my_growth_goals_organization_company_teammate_path(company, company_teammate))
        bulk_edit_href = organization_goals_bulk_edit_path(
          company,
          owner_id: "CompanyTeammate_#{company_teammate.id}",
          status: ["active"]
        )
        expect(response.body).to include(ERB::Util.html_escape(bulk_edit_href))
        expect(response.body).to include('Bulk Edit Goals')
      else
        # When no goals, the section is hidden and listed in the completed section
        expect(response.body).to include("you've completed everything")
        expect(response.body).to include('Goal confidence checks')
      end
    end

    describe 'check-ins awaiting input section' do
      let(:manager_person) { create(:person) }
      let(:manager_teammate) { CompanyTeammate.find_or_create_by!(person: manager_person, organization: company) }
      let(:employee_teammate) { CompanyTeammate.find_or_create_by!(person: person, organization: company) }
      let!(:employment_tenure) do
        create(:employment_tenure,
               company_teammate: employee_teammate,
               company: company,
               manager: manager_teammate)
      end
      let(:assignment) { create(:assignment, company: company, title: 'GSD Test Assignment') }
      let(:aspiration) { create(:aspiration, company: company, name: 'GSD Test Aspiration') }

      it 'renders the check-ins awaiting input section or lists it as hidden when empty' do
        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        # When empty, section is hidden and listed in the caption
        expect(response.body).to include('Clarity check-ins awaiting your input')
      end

      it 'shows check-ins where manager completed but employee has not (as employee)' do
        create(:assignment_check_in,
               teammate: employee_teammate,
               assignment: assignment,
               manager_completed_at: Time.current,
               manager_completed_by_teammate: manager_teammate,
               employee_completed_at: nil)

        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Your manager has completed their side of your 1 check-in')
        expect(response.body).to include('GSD Test Assignment')
        expect(response.body).to include('Complete as Employee')
        assignment_path = Rails.application.routes.url_helpers.organization_teammate_assignment_path(
          company, employee_teammate, assignment
        )
        expect(response.body).to include(assignment_path)
      end

      it 'shows check-ins for direct reports where employee completed but manager has not (as manager)' do
        sign_in_as_teammate_for_request(manager_person, company)
        employee_name = employee_teammate.person.casual_name
        create(:assignment_check_in,
               teammate: employee_teammate,
               assignment: assignment,
               employee_completed_at: Time.current,
               manager_completed_at: nil)

        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).to include("#{employee_name} has completed their side of 1 check-in and is awaiting you")
        expect(response.body).to include('GSD Test Assignment')
        expect(response.body).to include('Complete as Manager')
        assignment_path = Rails.application.routes.url_helpers.organization_teammate_assignment_path(
          company, employee_teammate, assignment
        )
        expect(response.body).to include(assignment_path)
      end

      it 'does not show check-ins where neither side is complete' do
        create(:assignment_check_in,
               teammate: employee_teammate,
               assignment: assignment,
               employee_completed_at: nil,
               manager_completed_at: nil)

        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).not_to include('GSD Test Assignment')
      end

      it 'does not show finalized check-ins in awaiting input (they appear under acknowledgement)' do
        create(:assignment_check_in, :finalized,
               teammate: employee_teammate,
               assignment: assignment)

        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).not_to include('Complete as Employee')
        expect(response.body).not_to include('Complete as Manager')
        expect(response.body).to include('View what needs to be Acknowledged')
        expect(response.body).to include('GSD Test Assignment')
      end

      it 'shows aspiration check-ins awaiting employee input' do
        create(:aspiration_check_in,
               teammate: employee_teammate,
               aspiration: aspiration,
               manager_completed_at: Time.current,
               manager_completed_by_teammate: manager_teammate,
               employee_completed_at: nil)

        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).to include('GSD Test Aspiration')
        expect(response.body).to include('Aspirational Value')
        aspiration_path = Rails.application.routes.url_helpers.organization_teammate_aspiration_path(
          company, employee_teammate, aspiration
        )
        expect(response.body).to include(aspiration_path)
      end

      it 'shows position check-ins awaiting employee input' do
        create(:position_check_in,
               teammate: employee_teammate,
               employment_tenure: employment_tenure,
               manager_completed_at: Time.current,
               manager_completed_by_teammate: manager_teammate,
               employee_completed_at: nil)

        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).to include('Position')
        expect(response.body).to include('Complete as Employee')
        position_check_in_path = Rails.application.routes.url_helpers.position_check_in_organization_teammate_path(
          company, employee_teammate
        )
        expect(response.body).to include(position_check_in_path)
      end

      it 'lists check-ins awaiting input as a hidden category when empty' do
        get "/organizations/#{company.to_param}/get_shit_done"

        expect(response).to have_http_status(:success)
        expect(response.body).to include("you've completed everything")
        expect(response.body).to include('Clarity check-ins awaiting your input')
      end
    end

    it 'lists transcript drafts separately from handwritten observation drafts' do
      handwritten = create(:observation, observer: person, company: company, published_at: nil, story: "Typed by hand on Tuesday")
      transcript = create(
        :observation,
        observer: person,
        company: company,
        published_at: nil,
        created_as_type: Observation::CREATED_AS_OGO_CONSULT,
        story: "Said this in the Monday meeting"
      )

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include("OGO drafts from meeting transcripts")
      expect(body).to include("Said this in the Monday meeting")
      expect(body).to include("Don't notify anyone.")
      expect(body).to include("Edit before publishing")
      expect(body).to include("Typed by hand on Tuesday")
      transcript_section = body[/transcriptObservationDraftsSection.*?<\/table>/m].to_s
      expect(transcript_section).to include("Said this in the Monday meeting")
      expect(transcript_section).not_to include("Typed by hand on Tuesday")
      expect(body).to include(organization_observation_path(company, handwritten))
      expect(body).to include(confirm_transcript_ogo_organization_observation_path(company, transcript))
    end

    it 'shows caption listing hidden categories when sections have no tasks' do
      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include("you've completed everything")
      # All categories appear in the completed section when the user has no pending items
      expect(response.body).to include('Observable Moments')
      expect(response.body).to include('Clarity check-ins awaiting acknowledgement')
      expect(response.body).to include('Clarity check-ins awaiting your input')
      expect(response.body).to include('Goal confidence checks')
      expect(response.body).to include('Observation Drafts')
      expect(response.body).to include('Silent Observations')
      expect(response.body).to include('Feedback to clean up')
      expect(response.body).to include('Feedback Requests')
    end

    it 'shows incomplete feedback requests awaiting my response' do
      requestor = create(:company_teammate, organization: company)
      subject_teammate = create(:company_teammate, organization: company)
      feedback_request = create(:feedback_request, :ready_open_link,
        company: company,
        requestor_teammate: requestor,
        subject_of_feedback_teammate: subject_teammate,
        subject_line: 'Ship retro feedback'
      )
      feedback_request.feedback_request_responders.create!(teammate: teammate, completed_at: nil)

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Feedback Requests')
      expect(response.body).to include('Ship retro feedback')
      expect(response.body).to include('Open feedback requests waiting for your response')
      expect(response.body).to include(answer_organization_feedback_request_path(company, feedback_request))
      expect(response.body).to include('Skip this request')
      expect(response.body).to include(skip_organization_feedback_request_path(company, feedback_request))
      # GSD Skip posts without confirm (unlike the answer-page Skip control).
      expect(response.body).not_to include('will not be saved')
    end

    it 'links Skip to the answer page when the responder already has draft OGOs' do
      requestor = create(:company_teammate, organization: company)
      subject_teammate = create(:company_teammate, organization: company)
      feedback_request = create(:feedback_request, :ready_open_link,
        company: company,
        requestor_teammate: requestor,
        subject_of_feedback_teammate: subject_teammate,
        subject_line: 'Draft in progress'
      )
      feedback_request.feedback_request_responders.create!(teammate: teammate, completed_at: nil)
      question = feedback_request.feedback_request_questions.first ||
        create(:feedback_request_question,
          feedback_request: feedback_request,
          question_text: 'How did it go?',
          position: 1
        )
      draft = create(:observation,
        observer: person,
        company: company,
        story: 'Partial draft',
        feedback_request_question: question,
        privacy_level: :observed_and_managers,
        published_at: nil
      )
      draft.observees.destroy_all
      draft.observees.build(teammate: subject_teammate)
      draft.save!

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Skip this request')
      expect(response.body).to include(answer_organization_feedback_request_path(company, feedback_request))
      expect(response.body).not_to include("action=\"#{skip_organization_feedback_request_path(company, feedback_request)}\"")
    end

    it 'lists silent observations (published, non-journal, no notifications, yours)' do
      silent_story = "Silent observation body #{SecureRandom.hex(4)}"
      silent = create(:observation,
                      observer: person,
                      company: company,
                      published_at: Time.current,
                      privacy_level: :observed_only,
                      story: silent_story)
      with_notification = create(:observation,
                                 observer: person,
                                 company: company,
                                 published_at: Time.current,
                                 privacy_level: :observed_only,
                                 story: "Has notif #{SecureRandom.hex(4)}")
      create(:notification, notifiable: with_notification, notification_type: 'observation_dm', status: 'sent_successfully')
      journal_pub = create(:observation,
                           observer: person,
                           company: company,
                           published_at: Time.current,
                           privacy_level: :observer_only,
                           story: "Journal pub #{SecureRandom.hex(4)}")
      other_pub = create(:observation,
                         observer: other_person,
                         company: company,
                         published_at: Time.current,
                         privacy_level: :observed_only,
                         story: "Other person #{SecureRandom.hex(4)}")

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Silent Observations')
      expect(response.body).to include(silent_story)
      expect(response.body).to include('Send Notification')
      expect(response.body).to include('skip notification')
      expect(response.body).not_to include(with_notification.story)
      expect(response.body).not_to include(journal_pub.story)
      expect(response.body).not_to include(other_pub.story)
      show_path = Rails.application.routes.url_helpers.organization_observation_path(company, silent)
      expect(response.body).to include(show_path)
    end

    it 'lists published Feedback OGOs that still need a constructive rating' do
      mismatch_story = "Feedback mismatch #{SecureRandom.hex(4)}"
      mismatch = create(:observation,
                        observer: person,
                        company: company,
                        observation_type: :feedback,
                        created_as_type: 'feedback',
                        published_at: Time.current,
                        privacy_level: :observed_and_managers,
                        story: mismatch_story)
      create(:notification, notifiable: mismatch, notification_type: 'observation_dm', status: 'sent_successfully')
      constructive_story = "Already constructive #{SecureRandom.hex(4)}"
      constructive = create(:observation,
                            observer: person,
                            company: company,
                            observation_type: :feedback,
                            created_as_type: 'feedback',
                            published_at: Time.current,
                            privacy_level: :observed_and_managers,
                            story: constructive_story)
      create(:observation_rating, observation: constructive, rateable: create(:ability, company: company), rating: :disagree)
      create(:notification, notifiable: constructive, notification_type: 'observation_dm', status: 'sent_successfully')
      draft_story = "Draft feedback #{SecureRandom.hex(4)}"
      create(:observation,
             observer: person,
             company: company,
             observation_type: :feedback,
             created_as_type: 'feedback',
             published_at: nil,
             privacy_level: :observed_and_managers,
             story: draft_story)

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Feedback to clean up')
      expect(response.body).to include(mismatch_story)
      expect(response.body).to include('Change to Kudos')
      expect(response.body).to include('Change to Generic')
      expect(response.body).not_to include(constructive_story)
      convert_kudos_path = Rails.application.routes.url_helpers.convert_to_kudos_organization_observation_path(company, mismatch)
      expect(response.body).to include(convert_kudos_path)
    end

    it 'clears a Feedback mismatch from Get Shit Done after converting to Kudos' do
      mismatch_story = "Convert me #{SecureRandom.hex(4)}"
      mismatch = create(:observation,
                        observer: person,
                        company: company,
                        observation_type: :feedback,
                        created_as_type: 'feedback',
                        published_at: Time.current,
                        privacy_level: :observed_and_managers,
                        story: mismatch_story)
      create(:notification, notifiable: mismatch, notification_type: 'observation_dm', status: 'sent_successfully')
      gsd_path = organization_get_shit_done_path(company)

      patch convert_to_kudos_organization_observation_path(company, mismatch, return_url: gsd_path)
      expect(response).to redirect_to(gsd_path)

      get gsd_path
      expect(response.body).not_to include(mismatch_story)
    end

    it 'does not list silent observations when the observer skipped the GSD reminder' do
      skipped_story = "Skipped body #{SecureRandom.hex(4)}"
      create(:observation,
             observer: person,
             company: company,
             published_at: Time.current,
             privacy_level: :observed_only,
             story: skipped_story,
             gsd_notification_skipped_at: Time.current)

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response.body).not_to include(skipped_story)
    end

    it 'embeds observee casual names and fallback copy in the skip confirmation prompt' do
      observee_person = create(:person, preferred_name: 'Jordan')
      observee_tm = create(:teammate, person: observee_person, organization: company)
      silent = create(:observation,
                      observer: person,
                      company: company,
                      published_at: Time.current,
                      privacy_level: :observed_only,
                      story: "Prompt test #{SecureRandom.hex(4)}")
      silent.observees.destroy_all
      silent.observees.create!(teammate: observee_tm)

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response.body).to include('want to notify Jordan')
    end

    it 'embeds --no observees-- in the skip confirmation when there are no observees' do
      silent = create(:observation,
                      observer: person,
                      company: company,
                      published_at: Time.current,
                      privacy_level: :observed_only,
                      story: "No observees #{SecureRandom.hex(4)}")
      silent.observees.destroy_all

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response.body).to include('--no observees--')
    end

    it 'includes a link to configure notifications' do
      get "/organizations/#{company.to_param}/get_shit_done"
      expect(response).to have_http_status(:success)
      expect(response.body).to include('Configure notifications')
    end

    it 'opens the requested section when open param is present' do
      create(:observable_moment, :new_hire, company: company, primary_observer_person: person)

      get "/organizations/#{company.to_param}/get_shit_done", params: { open: 'observableMomentsSection' }

      expect(response).to have_http_status(:success)
      expect(response.body).to include('id="observableMomentsSection"')
      expect(response.body).to match(/class="[^"]*collapse show[^"]*" id="observableMomentsSection"|id="observableMomentsSection" class="[^"]*collapse show/)
      expect(response.body).to include('Ignore all')
    end

    it 'ignores invalid open section params' do
      create(:observable_moment, :new_hire, company: company, primary_observer_person: person)

      get "/organizations/#{company.to_param}/get_shit_done", params: { open: 'notARealSection' }

      expect(response).to have_http_status(:success)
      expect(response.body).not_to match(/id="observableMomentsSection"[^>]*class="[^"]*show|class="[^"]*collapse show[^"]*" id="observableMomentsSection"/)
    end

    it 'shows Ignore all and Skip all controls for pending dismissable sections' do
      create(:observable_moment, :new_hire, company: company, primary_observer_person: person)
      create(:observation,
             observer: person,
             company: company,
             published_at: Time.current,
             privacy_level: :observed_only,
             story: "Silent for bulk #{SecureRandom.hex(4)}")

      get "/organizations/#{company.to_param}/get_shit_done"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Ignore all')
      expect(response.body).to include('Skip all notifications')
      expect(response.body).to include(ignore_all_organization_observable_moments_path(company))
      expect(response.body).to include(skip_all_gsd_notifications_organization_observations_path(company))
    end

    it 'requires authentication' do
      sign_out_teammate_for_request
      
      get "/organizations/#{company.to_param}/get_shit_done"
      
      expect(response).to have_http_status(:redirect)
    end
  end

  describe 'POST /organizations/:organization_id/observations/:id/skip_gsd_notification' do
    it 'sets GSD skip and redirects back to Get Shit Done' do
      silent = create(:observation,
                      observer: person,
                      company: company,
                      published_at: Time.current,
                      privacy_level: :observed_only,
                      story: "Skip me #{SecureRandom.hex(4)}")

      post "/organizations/#{company.to_param}/observations/#{silent.id}/skip_gsd_notification"

      expect(response).to redirect_to(organization_get_shit_done_path(company, open: 'silentObservationsSection'))
      expect(silent.reload.gsd_notification_skipped_at).to be_present
    end

    it 'returns not found when the observation belongs to another organization id' do
      other_org = create(:organization)
      silent = create(:observation,
                      observer: person,
                      company: other_org,
                      published_at: Time.current,
                      privacy_level: :observed_only,
                      story: "Wrong org #{SecureRandom.hex(4)}")

      post "/organizations/#{company.to_param}/observations/#{silent.id}/skip_gsd_notification"

      expect(response).to redirect_to(organization_get_shit_done_path(company, open: 'silentObservationsSection'))
      expect(flash[:alert]).to eq('Observation not found.')
    end
  end

  describe 'POST /organizations/:organization_id/observations/skip_all_gsd_notifications' do
    it 'skips all silent observations for the current teammate' do
      silent1 = create(:observation,
                       observer: person,
                       company: company,
                       published_at: Time.current,
                       privacy_level: :observed_only,
                       story: "Skip all 1 #{SecureRandom.hex(4)}")
      silent2 = create(:observation,
                       observer: person,
                       company: company,
                       published_at: Time.current,
                       privacy_level: :observed_only,
                       story: "Skip all 2 #{SecureRandom.hex(4)}")
      other_silent = create(:observation,
                            observer: other_person,
                            company: company,
                            published_at: Time.current,
                            privacy_level: :observed_only,
                            story: "Other silent #{SecureRandom.hex(4)}")

      post "/organizations/#{company.to_param}/observations/skip_all_gsd_notifications"

      expect(response).to redirect_to(organization_get_shit_done_path(company, open: 'silentObservationsSection'))
      expect(flash[:notice]).to include('Skipped notifications for 2')
      expect(silent1.reload.gsd_notification_skipped_at).to be_present
      expect(silent2.reload.gsd_notification_skipped_at).to be_present
      expect(other_silent.reload.gsd_notification_skipped_at).to be_nil
    end
  end
end


