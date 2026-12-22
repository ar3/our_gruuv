require 'rails_helper'

RSpec.describe ApplicationHelper, type: :helper do
  describe '#format_time_in_user_timezone' do
    let(:time) { Time.zone.parse('2025-07-21 14:30:00 UTC') }
    let(:person) { build(:person, timezone: 'Eastern Time (US & Canada)') }

    context 'when user has timezone set' do
      it 'formats time in user timezone' do
        formatted = helper.format_time_in_user_timezone(time, person)
        expect(formatted).to include('EDT') # Eastern Daylight Time
        expect(formatted).to include('10:30 AM') # 14:30 UTC = 10:30 AM EDT
      end
    end

    context 'when user has no timezone' do
      let(:person) { build(:person, timezone: nil) }

      it 'formats time in Eastern Time' do
        formatted = helper.format_time_in_user_timezone(time, person)
        expect(formatted).to include('EDT') # Eastern Daylight Time
        expect(formatted).to include('10:30 AM') # 14:30 UTC = 10:30 AM EDT
      end
    end

    context 'when no user provided and current_person not available' do
      it 'formats time in Eastern Time' do
        formatted = helper.format_time_in_user_timezone(time)
        expect(formatted).to include('EDT') # Eastern Daylight Time
        expect(formatted).to include('10:30 AM') # 14:30 UTC = 10:30 AM EDT
      end
    end

    context 'with different timezones' do
      it 'formats time in Pacific timezone' do
        person.timezone = 'Pacific Time (US & Canada)'
        formatted = helper.format_time_in_user_timezone(time, person)
        expect(formatted).to include('PDT') # Pacific Daylight Time
        expect(formatted).to include('7:30 AM') # 14:30 UTC = 7:30 AM PDT
      end

      it 'formats time in Central timezone' do
        person.timezone = 'Central Time (US & Canada)'
        formatted = helper.format_time_in_user_timezone(time, person)
        expect(formatted).to include('CDT') # Central Daylight Time
        expect(formatted).to include('9:30 AM') # 14:30 UTC = 9:30 AM CDT
      end
    end

    context 'with custom format' do
      it 'formats time with custom format string' do
        formatted = helper.format_time_in_user_timezone(time, person, format: '%m/%d/%Y %I:%M %p')
        expect(formatted).to match(/\d{2}\/\d{2}\/\d{4} \d{1,2}:\d{2} [AP]M/)
        expect(formatted).to include('10:30 AM')
      end

      it 'formats date-only with custom format' do
        formatted = helper.format_time_in_user_timezone(time, person, format: '%B %d, %Y')
        expect(formatted).to include('July 21, 2025')
        expect(formatted).not_to include('AM')
        expect(formatted).not_to include('PM')
      end
    end

    context 'with nil time' do
      it 'returns empty string' do
        formatted = helper.format_time_in_user_timezone(nil, person)
        expect(formatted).to eq('')
      end
    end
  end

  describe '#format_date_in_user_timezone' do
    let(:time) { Time.zone.parse('2025-07-21 14:30:00 UTC') }
    let(:person) { build(:person, timezone: 'Eastern Time (US & Canada)') }

    context 'with default format' do
      it 'formats date in user timezone' do
        formatted = helper.format_date_in_user_timezone(time, person)
        expect(formatted).to include('July 21, 2025')
        expect(formatted).not_to include('AM')
        expect(formatted).not_to include('PM')
      end
    end

    context 'with custom format' do
      it 'formats date with custom format string' do
        formatted = helper.format_date_in_user_timezone(time, person, format: '%m/%d/%Y')
        expect(formatted).to match(/\d{2}\/\d{2}\/\d{4}/)
        expect(formatted).to include('07/21/2025')
      end

      it 'formats date with abbreviated month format' do
        formatted = helper.format_date_in_user_timezone(time, person, format: '%b %d, %Y')
        expect(formatted).to include('Jul 21, 2025')
      end
    end

    context 'with different timezones' do
      it 'formats date correctly across timezone boundaries' do
        # Time that's 11:30 PM EST on Jan 1, which is Jan 2 in PST
        late_night_time = Time.zone.parse('2025-01-02 04:30:00 UTC') # 11:30 PM EST Jan 1
        person.timezone = 'Pacific Time (US & Canada)'
        formatted = helper.format_date_in_user_timezone(late_night_time, person, format: '%B %d, %Y')
        expect(formatted).to match(/January \d{1,2}, 2025/) # Should show Jan 1 in PST (8:30 PM)
        expect(formatted).to include('2025')
      end
    end
  end

  describe '#available_timezones' do
    it 'returns array of timezone options' do
      timezones = helper.available_timezones
      expect(timezones).to be_an(Array)
      expect(timezones.first).to be_an(Array)
      expect(timezones.first.length).to eq(2)
      
      # Check that common timezones are included
      timezone_names = timezones.map(&:first)
      expect(timezone_names).to include('Eastern Time (US & Canada)')
      expect(timezone_names).to include('Pacific Time (US & Canada)')
      expect(timezone_names).to include('Central Time (US & Canada)')
      expect(timezone_names).to include('UTC')
    end
  end

  describe '#render_markdown' do
    it 'renders inline markdown inside double-quoted text' do
      text = '**Learning Frequency**: squadmates agree: "_We are deliberately_ **learning** so much... ' \
             'per [quarter](https://google.com)".'
      html = helper.render_markdown(text)

      expect(html).to include('<strong>Learning Frequency</strong>')
      # Redcarpet is configured with underline: true, so _x_ renders as <u>, not <em>.
      expect(html).to include('<u>We are deliberately</u>')
      expect(html).to include('<strong>learning</strong>')
      expect(html).to include('<a href="https://google.com">quarter</a>')
      expect(html).not_to include('<q>')
    end
  end

  describe 'S.E.E. 20 helpers' do
    describe '#see_20_tooltip_title' do
      it 'returns the S.E.E. 20 tagline' do
        expect(helper.see_20_tooltip_title).to eq("Don't just meet; Sync – Execute – and Evolve")
      end
    end

    describe '#see_20_label_with_tooltip' do
      it 'returns HTML span with S.E.E. 20 text and tooltip attributes' do
        html = helper.see_20_label_with_tooltip
        expect(html).to include('S.E.E. 20')
        # Title is HTML-escaped in the attribute (e.g. apostrophe → &#39;)
        expect(html).to include('title=')
        expect(html).to include('Don')
        expect(html).to include('Sync – Execute – and Evolve')
        expect(html).to include('data-bs-toggle="tooltip"')
        expect(html).to include('data-bs-placement="top"')
      end
    end
  end

  describe '#consult_step3_review_bundle' do
    it 'sorts candidates by matched cue start time, not by person' do
      early_text = 'Early shout out with enough overlapping text for cue matching'
      late_text = 'Later shout out with enough overlapping text for cue matching'
      cues = [
        {
          'id' => 'late-cue',
          'start' => '00:10:00.000',
          'end' => '00:10:05.000',
          'start_ms' => 600_000,
          'end_ms' => 605_000,
          'text' => late_text
        },
        {
          'id' => 'early-cue',
          'start' => '00:01:00.000',
          'end' => '00:01:05.000',
          'start_ms' => 60_000,
          'end_ms' => 65_000,
          'text' => early_text
        }
      ]
      items = [
        { 'id' => 'late-item', 'quote' => late_text, 'full_quote' => late_text },
        { 'id' => 'early-item', 'quote' => early_text, 'full_quote' => early_text }
      ]

      bundle = helper.consult_step3_review_bundle(items, cues: cues)

      expect(bundle[:items].map { |item| item[:id] }).to eq(%w[early-item late-item])
      expect(
        helper.consult_item_timestamp_label(
          bundle[:items].first,
          cue_links_by_item: bundle[:cue_links],
          cue_by_id: bundle[:cue_by_id]
        )
      ).to eq('00:01:00.000 – 00:01:05.000')
    end
  end

  describe '#consult_suggested_rateables' do
    it 'coerces an indexed hash into an array of hashes' do
      rows = helper.consult_suggested_rateables(
        'suggested_rateables' => {
          '0' => { 'rateable_name' => 'Collaboration', 'confidence' => '0.85' },
          '1' => { 'rateable_name' => 'Delivery', 'confidence' => '0.7' }
        }
      )

      expect(rows).to be_a(Array)
      expect(rows.size).to eq(2)
      expect(rows.first).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(rows.map { |row| row[:rateable_name] }).to eq(%w[Collaboration Delivery])
    end
  end

  describe '#consult_rateable_confidence_tooltip' do
    it 'uses a/an and the rating display label' do
      expect(
        helper.consult_rateable_confidence_tooltip(
          'confidence' => 0.85,
          'suggested_rating' => 'strongly_agree',
          'rateable_type' => 'Ability',
          'rateable_name' => 'Collaboration'
        )
      ).to eq('OG is 85% confident that this is an exceptional example of the Ability Collaboration')

      expect(
        helper.consult_rateable_confidence_tooltip(
          'confidence' => 0.7,
          'suggested_rating' => 'agree',
          'rateable_type' => 'Aspiration',
          'rateable_name' => 'Work Together'
        )
      ).to eq('OG is 70% confident that this is a strong example of the Value Work Together')
    end
  end

  describe '#consult_cue_debug_pill' do
    it 'includes caption blocks, AI split index, and first-pass reason' do
      pill = helper.consult_cue_debug_pill(
        { 'merged' => true, 'source_block_count' => 3 },
        {
          'split_source' => 'ai_moment',
          'moment_index' => 2,
          'moments_count' => 3,
          'first_pass_reason' => 'praise'
        }
      )

      expect(pill[:label]).to eq('3 caption blocks · AI split 2/3 · praise')
      expect(pill[:title]).to include('3 nearby caption blocks merged')
      expect(pill[:title]).to include('moment 2')
      expect(pill[:title]).to include('AI reason: praise')
    end

    it 'labels discourse-marker splits' do
      pill = helper.consult_cue_debug_pill(
        { 'merged' => true, 'source_block_count' => 2, 'split_from_cue_id' => 'cue-1' },
        { 'split_source' => 'discourse_marker', 'first_pass_reason' => 'new observee Polly after My next two' }
      )

      expect(pill[:label]).to eq('2 caption blocks · marker split · new observee Polly after My next two')
      expect(pill[:title]).to include('discourse marker')
    end
  end
end 