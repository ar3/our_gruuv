# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Digest::SlackMessageBuilderService do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { create(:company_teammate, person: person, organization: organization) }

  before do
    create(:employment_tenure, teammate: teammate, company: organization, started_at: 1.year.ago, ended_at: nil)
    teammate.update!(first_employed_at: 1.year.ago)
  end

  describe '#main_message' do
    it 'returns hash with :blocks and :text' do
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.main_message

      expect(result).to have_key(:blocks)
      expect(result).to have_key(:text)
      expect(result[:blocks]).to be_an(Array)
      expect(result[:text]).to be_a(String)
    end

    it 'uses company label for get_shit_done in the message when no items' do
      create(:company_label_preference, company: organization.root_company || organization, label_key: 'get_shit_done', label_value: 'Action Items')
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.main_message

      expect(result[:text]).to include('Action Items')
    end

    it 'includes a link to configure digest in blocks' do
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.main_message

      context_block = result[:blocks].find { |b| b[:type] == 'context' }
      expect(context_block).to be_present
      expect(context_block.dig(:elements, 0, :text)).to include('Digest settings').or include('digest')
    end
  end

  describe '#gsd_thread_payloads' do
    it 'returns array of payloads, each with :blocks and :text' do
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.gsd_thread_payloads

      expect(result).to be_an(Array)
      expect(result).not_to be_empty
      result.each do |payload|
        expect(payload).to have_key(:blocks)
        expect(payload).to have_key(:text)
      end
      # With no items, single "All categories are clear." thread
      expect(result.first[:text]).to include('All categories are clear')
    end

    it 'returns one thread per GSD category that has items' do
      company = organization.root_company || organization
      goal = create(:goal, owner: teammate, creator: teammate, title: 'My Goal')
      manager_teammate = CompanyTeammate.find_or_create_by!(person: create(:person), organization: organization)
      assignment = create(:assignment, company: company)
      check_in = create(:assignment_check_in,
                        teammate: teammate,
                        assignment: assignment,
                        manager_completed_at: 1.day.ago,
                        manager_completed_by_teammate: manager_teammate,
                        employee_completed_at: nil)
      gsd_items = {
        total_pending: 2,
        observable_moments: [],
        maap_snapshots: [],
        observation_drafts: [],
        goals_needing_check_in: [goal],
        check_ins_awaiting_input: [check_in]
      }
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: gsd_items))
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: []))

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.gsd_thread_payloads

      expect(result.length).to eq(2) # Goal confidence checks + Clarity check-ins awaiting your input
      expect(result.map { |p| p[:text] }.join).to include('Goal confidence checks')
      expect(result.map { |p| p[:text] }.join).to include('Clarity check-ins awaiting your input')
    end

    it 'escapes user content so Slack mrkdwn does not get invalid_blocks (e.g. < and > in goal titles)' do
      goal = create(:goal, owner: teammate, creator: teammate, title: 'Goal with <angle> brackets & ampersand')
      gsd_items = {
        total_pending: 1,
        observable_moments: [], maap_snapshots: [], observation_drafts: [],
        goals_needing_check_in: [goal],
        check_ins_awaiting_input: []
      }
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: gsd_items))
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: []))

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.gsd_thread_payloads

      goal_payload = result.find { |p| p[:text].include?('Goal') }
      expect(goal_payload).to be_present
      expect(goal_payload[:text]).not_to include('<angle>')
      expect(goal_payload[:text]).to include('&lt;angle&gt;').or include('&amp;')
    end

    it 'formats check-ins awaiting input as subject (other person checked-in time ago)' do
      company = organization.root_company || organization
      manager_person = create(:person, first_name: 'Manager', last_name: 'User')
      manager_teammate = CompanyTeammate.find_or_create_by!(person: manager_person, organization: organization)
      assignment = create(:assignment, company: company, title: 'Q1 Revenue Target')
      check_in = create(:assignment_check_in,
                        teammate: teammate,
                        assignment: assignment,
                        manager_completed_at: 2.days.ago,
                        manager_completed_by_teammate: manager_teammate,
                        employee_completed_at: nil)
      gsd_items = {
        total_pending: 1,
        observable_moments: [],
        maap_snapshots: [],
        observation_drafts: [],
        goals_needing_check_in: [],
        check_ins_awaiting_input: [check_in]
      }
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: gsd_items))
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: []))

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.gsd_thread_payloads

      check_in_payload = result.find { |p| p[:text].include?('Q1 Revenue Target') }
      expect(check_in_payload).to be_present
      expect(check_in_payload[:text]).to include('Manager')
      expect(check_in_payload[:text]).to match(/checked-in \d+ (day|days) ago/)
    end

    it 'includes a Feedback to clean up thread when mismatches are present' do
      observation = create(:observation,
                           observer: person,
                           company: organization,
                           observation_type: :feedback,
                           created_as_type: 'feedback',
                           published_at: Time.current,
                           privacy_level: :observed_and_managers,
                           story: 'Needs a constructive rating')
      gsd_items = {
        total_pending: 1,
        observable_moments: [],
        maap_snapshots: [],
        pending_acknowledgements: [],
        observation_drafts: [],
        silent_observations: [],
        feedback_expectation_mismatches: [observation],
        goals_needing_check_in: [],
        check_ins_awaiting_input: []
      }
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: gsd_items))
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: []))

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.gsd_thread_payloads

      payload = result.find { |p| p[:text].include?('Feedback to clean up') }
      expect(payload).to be_present
      expect(payload[:text]).to include('Needs a constructive rating')
    end

    it 'includes a Clarity check-ins awaiting acknowledgement thread when pending' do
      company = organization.root_company || organization
      assignment = create(:assignment, company: company, title: 'Acknowledge Me Assignment')
      check_in = create(:assignment_check_in, :officially_completed,
                        teammate: teammate,
                        assignment: assignment,
                        official_check_in_completed_at: 1.day.ago)
      gsd_items = {
        total_pending: 1,
        observable_moments: [],
        maap_snapshots: [],
        pending_acknowledgements: [check_in],
        pending_acknowledgement_count: 1,
        observation_drafts: [],
        silent_observations: [],
        feedback_expectation_mismatches: [],
        goals_needing_check_in: [],
        check_ins_awaiting_input: []
      }
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: gsd_items))
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: []))

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.gsd_thread_payloads
      main = builder.main_message

      payload = result.find { |p| p[:text].include?('Clarity check-ins awaiting acknowledgement') }
      expect(payload).to be_present
      expect(payload[:text]).to include('Acknowledge Me Assignment')
      expect(payload[:text]).to include('Acknowledge')
      expect(main[:blocks].first.dig(:text, :text)).to include('Clarity check-ins awaiting acknowledgement')
    end
  end

  describe '#about_me_main_payload' do
    it 'includes About Me reminder header and summary only' do
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.about_me_main_payload

      header_text = result[:blocks].first.dig(:text, :text)
      expect(header_text).to match(/\|About Me reminder> for /)
      expect(header_text).to include('healthy')
      expect(header_text).to match(
        /\d+ <https?:\/\/[^|]+\|About #{Regexp.escape(person.casual_name)}> sections are healthy/
      )
      expect(header_text).not_to include('How we get more clear this week:')
      expect(header_text).not_to include('Weekly areas of focus')
      expect(header_text).not_to match(/\|Weekly areas of focus>/)
      expect(result[:text]).to include('healthy')
      expect(result[:text]).not_to include('It is time for your weekly 1:1.')
    end
  end

  describe '#one_on_one_main_payload' do
    it 'leads with Do/CTA + button, omits supporting question, and labels specifics list like the UI' do
      allow(OneOnOne::PriorityCarouselBuilder).to receive(:call).and_return(
        {
          priorities: [
            {
              needs_attention: true,
              title: 'Example priority?',
              reason: 'Example reason that explains why.',
              cta_kind: :my_growth_goals,
              cta_label: 'Create goals',
              concrete_items: [{ label: 'Goal Alpha', url: 'https://example.com/goals/1' }],
              remaining_count: 0
            }
          ],
          needs_attention_count: 1,
          total_count: 13,
          first_attention_index: 0
        }
      )

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.one_on_one_main_payload

      header_text = result[:blocks].first.dig(:text, :text)
      expect(header_text).to match(/: this week's <[^|]+\|One Clarity Action>/)
      expect(header_text).to include('utm_campaign=one_on_one')
      expect(header_text).to include('utm_content=hub_header')
      expect(header_text).to include("Do — #{person.casual_name}:")
      expect(header_text).to include('Create goals')
      expect(header_text).not_to include('Example priority?')
      expect(header_text).not_to include('utm_content=primary_action_link')
      expect(header_text).not_to include('|Create goals>')
      expect(header_text).not_to include('How we get more clear this week:')
      expect(header_text).not_to include('OG says the answer is yes')
      expect(header_text).not_to include('Example reason that explains why')

      button_block = result[:blocks].find { |b| b[:type] == 'actions' }
      expect(button_block).to be_present
      button = button_block.dig(:elements, 0)
      expect(button[:type]).to eq('button')
      expect(button[:style]).to eq('primary')
      expect(button.dig(:text, :text)).to eq('Create goals')
      expect(button[:url]).to include('utm_content=primary_action_button')

      bullets_block = result[:blocks].find { |b| b.dig(:text, :text).to_s.include?('More specifics of what your next clarity action could be') }
      expect(bullets_block).to be_present
      expect(bullets_block.dig(:text, :text)).to include('Goal Alpha')

      expect(result[:text]).to eq("#{person.display_name}'s One Clarity Action: Create goals")
      expect(result[:text]).not_to include('It is time for your weekly 1:1.')
      expect(result[:text]).not_to include('sections are healthy')
    end
  end

  describe '#one_on_one_thread_payload' do
    it 'puts configure-day in context, then 2nd and 3rd priorities without why copy' do
      prefs = UserPreference.for_person(person)
      prefs.update_preference('about_me_weekly_day', '2')

      allow(OneOnOne::PriorityCarouselBuilder).to receive(:call).and_return(
        {
          priorities: [
            {
              needs_attention: true,
              title: 'First priority?',
              reason: 'First explanation.',
              cta_kind: :my_growth_goals,
              cta_label: 'Create goals'
            },
            {
              needs_attention: true,
              title: 'Second priority',
              reason: 'Second explanation.',
              cta_kind: :my_growth_goals,
              cta_label: 'Grow by goals'
            },
            {
              needs_attention: true,
              title: 'Third priority',
              reason: 'Third explanation.',
              cta_kind: :my_growth_goals,
              cta_label: 'View goals'
            }
          ],
          needs_attention_count: 3,
          total_count: 13,
          first_attention_index: 0
        }
      )

      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.one_on_one_thread_payload

      context_block = result[:blocks].find { |b| b[:type] == 'context' }
      expect(context_block).to be_present
      expect(context_block.dig(:elements, 0, :text)).to include('configure your notifications')
      expect(context_block.dig(:elements, 0, :text)).to include('Tuesday')

      expect(result[:text]).not_to include('why was that important')
      expect(result[:text]).not_to include('Why this is important')
      expect(result[:text]).not_to include('First explanation.')
      expect(result[:text]).not_to include('Second explanation.')
      expect(result[:text]).not_to include('Third explanation.')

      expect(result[:text]).to include('utm_content=configure_day')
      expect(result[:text]).to include('3 of 13 need attention')
      expect(result[:text]).to include('next two moves to consider')
      expect(result[:text]).to include('Second priority')
      expect(result[:text]).to include('Third priority')
      expect(result[:text]).to include('*Do:*')
      expect(result[:text]).not_to include('First priority?')
      expect(result[:text]).not_to include('Primary action')
    end
  end

  describe '#thread2_about_me' do
    it 'uses absolute URLs in section detail links' do
      sections = [
        {
          key: :goals,
          status: :red,
          explanation_sentence: 'No active goals.'
        }
      ]
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: sections))
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: { total_pending: 0 }))

      builder = described_class.new(teammate: teammate, organization: organization)
      text = builder.thread2_about_me[:text]

      expect(text).to match(/<https?:\/\/[^|]+\|Active Goals>/)
      expect(text).not_to match(/<\/organizations/)
    end

    it 'returns detailed section content without weekly summary sentence' do
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.thread2_about_me

      expect(result).to have_key(:blocks)
      expect(result).to have_key(:text)
      expect(result[:text]).to include('NEEDS MOST ATTENTION').or include('NEEDS SOME ATTENTION').or include('HEALTHY')
      expect(result[:text]).not_to include('It is time for your weekly 1:1.')
    end
  end

  describe '#short_summary_for_sms' do
    it 'returns a plain string suitable for SMS' do
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.short_summary_for_sms

      expect(result).to be_a(String)
      expect(result).not_to include('*')
    end

    it 'uses company label for get_shit_done in the summary' do
      create(:company_label_preference, company: organization.root_company || organization, label_key: 'get_shit_done', label_value: 'My List')
      # Stub so we get the "all clear" branch which includes the GSD label
      gsd_items = { total_pending: 0, observable_moments: [], maap_snapshots: [], observation_drafts: [], goals_needing_check_in: [], check_ins_awaiting_input: [] }
      allow(GetShitDoneQueryService).to receive(:new).and_return(instance_double(GetShitDoneQueryService, all_pending_items: gsd_items))
      allow(Digest::AboutMeContentService).to receive(:new).and_return(instance_double(Digest::AboutMeContentService, sections: []))
      builder = described_class.new(teammate: teammate, organization: organization)
      result = builder.short_summary_for_sms

      expect(result).to include('My List')
    end
  end
end
