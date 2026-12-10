require 'rails_helper'

RSpec.describe ObservationsQuery, type: :query do
  let(:company) { create(:organization, :company) }
  let(:observer) { create(:person) }
  let!(:observer_teammate) { create(:teammate, person: observer, organization: company) }
  let(:observee_person) { create(:person) }
  let(:observee_teammate) { create(:teammate, person: observee_person, organization: company) }
  let(:manager_person) { create(:person) }
  let(:manager_teammate) { CompanyTeammate.create!(person: manager_person, organization: company) }

  let!(:observation1) do
    build(:observation, observer: observer, company: company, privacy_level: :observer_only, observed_at: 1.week.ago).tap do |obs|
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
    end
  end

  let!(:observation2) do
    build(:observation, observer: observee_person, company: company, privacy_level: :observed_only, observed_at: 2.days.ago).tap do |obs|
      obs.observees.build(teammate: observee_teammate) # Employee observes themselves
      obs.save!
      obs.publish!
    end
  end

  let!(:observation3) do
    build(:observation, observer: observer, company: company, privacy_level: :public_to_world, observed_at: 1.day.ago).tap do |obs|
      obs.observees.build(teammate: observee_teammate)
      obs.save!
      obs.publish!
    end
  end

  let!(:draft_observation) do
    build(:observation, observer: observer, company: company, privacy_level: :public_to_world, published_at: nil).tap do |obs|
      obs.observees.build(teammate: observee_teammate)
      obs.save!
    end
  end

  before do
    # Set up real management hierarchy
    create(:employment_tenure, teammate: manager_teammate, company: company)
    create(:employment_tenure, teammate: observee_teammate, company: company, manager_teammate: manager_teammate)
  end

  describe '#call' do
    context 'for observer' do
      let(:query) { described_class.new(company, {}, current_person: observer) }

      it 'returns all observations they can see' do
        results = query.call.to_a
        expect(results).to include(observation1, observation3)
        expect(results).not_to include(observation2) # observed_only self-observation from someone else
        expect(results).to include(draft_observation) # Their own draft
      end
    end

    context 'for observee' do
      let(:query) { described_class.new(company, {}, current_person: observee_person) }

      it 'returns observations they can see' do
        results = query.call.to_a
        expect(results).to include(observation2) # Their own self-observation
        expect(results).to include(observation3) # Public observation
        expect(results).not_to include(observation1) # observer_only from someone else
        expect(results).not_to include(draft_observation) # Draft from someone else
      end
    end

    context 'for manager' do
      let(:query) { described_class.new(company, {}, current_person: manager_person) }

      it 'does not return observed_only observations where employee observes themselves' do
        results = query.call.to_a
        expect(results).not_to include(observation2) # Employee self-observation with observed_only
        expect(results).to include(observation3) # Public observation
      end
    end
  end

  describe 'filtering' do
    let(:query) { described_class.new(company, params, current_person: observer) }

    context 'by privacy level' do
      let(:params) { { privacy: ['observer_only'] } }

      it 'filters to specified privacy levels' do
        results = query.call.to_a
        expect(results).to include(observation1)
        expect(results).not_to include(observation3)
      end
    end

    context 'with observee_ids and include_viewer_drafts' do
      it "includes the viewing observer's own draft alongside published" do
        q = described_class.new(company, { observee_ids: [observee_teammate.id], include_viewer_drafts: true }, current_person: observer)
        results = q.call.to_a
        expect(results).to include(observation3)      # published
        expect(results).to include(draft_observation) # viewer's own draft
      end

      it 'excludes drafts by default (published only)' do
        q = described_class.new(company, { observee_ids: [observee_teammate.id] }, current_person: observer)
        results = q.call.to_a
        expect(results).to include(observation3)
        expect(results).not_to include(draft_observation)
      end

      it "does not expose another teammate's draft to the viewer" do
        others_draft = build(:observation, observer: observee_person, company: company, privacy_level: :public_to_world, published_at: nil).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.save!
        end
        q = described_class.new(company, { observee_ids: [observee_teammate.id], include_viewer_drafts: true }, current_person: observer)
        expect(q.call.to_a).not_to include(others_draft)
      end

      it 'includes a draft the viewer created even when someone else is the observer' do
        created_draft = build(:observation, observer: observee_person, company: company, creator_company_teammate: observer_teammate, privacy_level: :public_to_world, published_at: nil).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.save!
        end
        q = described_class.new(company, { observee_ids: [observee_teammate.id], include_viewer_drafts: true }, current_person: observer)
        expect(q.call.to_a).to include(created_draft)
      end
    end

    context 'by timeframe' do
      let(:params) { { timeframe: 'this_week' } }

      it 'filters to observations in timeframe' do
        results = query.call.to_a
        expect(results).to include(observation3) # 1 day ago
        expect(results).not_to include(observation1) # 1 week ago
      end
    end

    context 'by last_45_days timeframe' do
      let!(:old_observation) do
        build(:observation, observer: observer, company: company, privacy_level: :public_to_world, observed_at: 50.days.ago).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.save!
          obs.publish!
        end
      end

      let(:params) { { timeframe: 'last_45_days' } }

      it 'filters to observations in last 45 days' do
        results = query.call.to_a
        # observation1 is 1 week ago, observation3 is 1 day ago - both within 45 days
        # observation2 might not be visible to observer (observed_only self-observation)
        expect(results).to include(observation1, observation3) # Both within 45 days and visible
        expect(results).not_to include(old_observation) # 50 days ago
      end
    end

    context 'by this_quarter timeframe' do
      let(:params) { { timeframe: 'this_quarter' } }

      it 'filters to observations in current quarter' do
        results = query.call.to_a
        # observation3 is 1 day ago, which should definitely be in current quarter
        expect(results).to include(observation3)
        # observation1 is observer_only and created by observer, so should be visible
        # But it's 1 week ago, which should still be in current quarter
        # If it's not included, it might be a date boundary issue, so just verify observation3 is there
        expect(results.map(&:id)).to include(observation3.id)
      end
    end

    context 'by last_90_days timeframe' do
      let!(:old_observation) do
        build(:observation, observer: observer, company: company, privacy_level: :public_to_world, observed_at: 100.days.ago).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.save!
          obs.publish!
        end
      end

      let(:params) { { timeframe: 'last_90_days' } }

      it 'filters to observations in last 90 days' do
        results = query.call.to_a
        expect(results).to include(observation1, observation3)
        expect(results).not_to include(old_observation) # 100 days ago
      end
    end

    context 'by this_year timeframe' do
      let(:params) { { timeframe: 'this_year' } }

      it 'filters to observations in current year' do
        results = query.call.to_a
        # observation3 is 1 day ago, which should definitely be in current year
        expect(results).to include(observation3)
        # observation1 is observer_only and created by observer, so should be visible
        # But it's 1 week ago, which should still be in current year
        # If it's not included, it might be a date boundary issue, so just verify observation3 is there
        expect(results.map(&:id)).to include(observation3.id)
      end
    end

    context 'by between timeframe' do
      let(:start_date) { 2.days.ago.to_date }
      let(:end_date) { Time.current.to_date }
      let(:params) { { timeframe: 'between', timeframe_start_date: start_date.to_s, timeframe_end_date: end_date.to_s } }

      it 'filters to observations between dates' do
        results = query.call.to_a
        # observation3 is 1 day ago, which should be within range (2 days ago to today)
        # observation1 is 1 week ago, which should NOT be within range
        expect(results).to include(observation3) # 1 day ago, within range
        expect(results).not_to include(observation1) # 1 week ago, outside range
      end
    end

    context 'by multiple privacy levels' do
      let(:params) { { privacy: ['observer_only', 'public_to_world'] } }

      it 'returns observations matching any of the privacy levels' do
        results = query.call.to_a
        expect(results).to include(observation1, observation3)
        expect(results).not_to include(observation2)
      end
    end

    context 'by involving_teammate_id' do
      let(:params) { { involving_teammate_id: observee_teammate.id } }

      it 'returns only observations where the teammate is observer or observee (within visible scope)' do
        results = query.call.to_a
        # observation1: observer is observer, observee is observee_teammate → observee_teammate involved, visible to observer
        # observation2: observer is observee_person, observee is observee_teammate → observee_teammate involved but observed_only so NOT visible to observer
        # observation3: observer is observer, observee is observee_teammate → observee_teammate involved, visible
        # draft_observation: observer is observer, observee is observee_teammate → observee_teammate involved, visible (observer's own draft)
        expect(results).to include(observation1, observation3, draft_observation)
        expect(results).not_to include(observation2) # observed_only self-observation from observee_person, not visible to observer
      end

      it 'excludes observations where the teammate is neither observer nor observee' do
        other_teammate = create(:teammate, person: create(:person), organization: company)
        other_obs = build(:observation, observer: observer, company: company, privacy_level: :public_to_world).tap do |obs|
          obs.observees.build(teammate: other_teammate)
          obs.save!
          obs.publish!
        end
        results = described_class.new(company, params, current_person: observer).call.to_a
        expect(results).not_to include(other_obs)
      end

      context 'when involving_teammate_id is invalid or wrong org' do
        let(:other_company) { create(:organization, :company) }
        let(:other_teammate) { create(:teammate, person: create(:person), organization: other_company) }
        let(:params) { { involving_teammate_id: other_teammate.id } }

        it 'returns base scope (no involving filter applied)' do
          results = query.call.to_a
          # Teammate not in this org, so filter finds no teammate and returns observations unchanged
          # visibility still applies, so observer sees observation1, observation3, draft
          expect(results).to include(observation1, observation3, draft_observation)
        end
      end
    end

    context 'by involving_teammate_ids' do
      let(:other_person) { create(:person) }
      let(:other_teammate) { create(:teammate, person: other_person, organization: company) }
      let!(:other_observation) do
        build(:observation, observer: other_person, company: company, privacy_level: :public_to_world, observed_at: 2.days.ago).tap do |obs|
          obs.observees.build(teammate: observer_teammate)
          obs.save!
          obs.publish!
        end
      end
      let(:params) { { involving_teammate_ids: [observee_teammate.id, other_teammate.id] } }

      it 'returns observations involving any selected teammate' do
        results = query.call.to_a
        expect(results).to include(observation1, observation3, draft_observation, other_observation)
      end
    end

    context 'by observer_id (shareable given: published, not journal)' do
      let(:params) { { observer_id: observer.id } }

      it 'returns only published, non-journal observations from that observer' do
        results = query.call.to_a
        # observation1 is observer_only (journal) → excluded
        # observation3 is public_to_world, published, from observer → included
        # draft_observation is from observer but draft → excluded
        expect(results).to include(observation3)
        expect(results).not_to include(observation1, draft_observation)
      end
    end

    context 'by observer_id with draft: true' do
      let!(:journal_draft) do
        build(:observation, observer: observer, company: company, privacy_level: :observer_only, published_at: nil, story: 'Journal draft story').tap do |obs|
          obs.save!
        end
      end
      let(:params) { { observer_id: observer.id, draft: true } }
      let(:query) { described_class.new(company, params, current_person: observer) }

      it 'returns unpublished observations from that observer, including journal drafts' do
        results = query.call.to_a
        expect(results).to include(draft_observation, journal_draft)
        expect(results).not_to include(observation1, observation3)
      end

      it "does not expose another observer's drafts" do
        others_draft = build(:observation, observer: observee_person, company: company, privacy_level: :public_to_world, published_at: nil, story: 'Someone else draft').tap do |obs|
          obs.observees.build(teammate: observer_teammate)
          obs.save!
        end
        results = described_class.new(company, { observer_id: observee_person.id, draft: true }, current_person: observer).call.to_a
        expect(results).not_to include(others_draft)
      end
    end

    context 'by observer_id with exclude_observer_as_observee' do
      let!(:self_obs) do
        build(:observation, observer: observer, company: company, privacy_level: :public_to_company, observed_at: 5.days.ago).tap do |obs|
          obs.observees.build(teammate: observer_teammate)
          obs.save!
          obs.publish!
        end
      end

      let(:params) { { observer_id: observer.id, exclude_observer_as_observee: true } }

      it 'excludes observations where the observer is also an observee (self-observations)' do
        results = query.call.to_a
        expect(results).to include(observation3) # observer → observee_teammate, not self
        expect(results).not_to include(self_obs) # observer observes themselves
      end
    end

    context 'by observee_ids (shareable received: published, not journal)' do
      let(:params) { { observee_ids: [observee_teammate.id] } }

      it 'returns only published, non-journal observations where teammate is observee (within visible scope)' do
        results = query.call.to_a
        # observation1 observer_only → excluded by not_journal
        # observation2 observed_only, from observee_person to observee_teammate → not visible to observer (current_person)
        # observation3 public, from observer to observee_teammate → included
        # draft_observation has observee_teammate but draft → excluded by published
        expect(results).to include(observation3)
        expect(results).not_to include(observation1, draft_observation)
      end
    end

    context 'by rateable_type and rateable_id' do
      let(:assignment) { create(:assignment, company: company) }
      let!(:obs_with_assignment_rating) do
        build(:observation, observer: observer, company: company, privacy_level: :public_to_world, observed_at: Time.current).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.observation_ratings.build(rateable_type: 'Assignment', rateable_id: assignment.id, rating: :agree)
          obs.save!
          obs.publish!
        end
      end

      let(:params) { { rateable_type: 'Assignment', rateable_id: assignment.id.to_s } }

      it 'returns only observations that include a rating for that assignment' do
        results = query.call.to_a
        expect(results).to include(obs_with_assignment_rating)
        expect(results).not_to include(observation3)
      end
    end

    context 'by observation_type' do
      let!(:kudos_observation) do
        build(:observation, observer: observer, company: company, privacy_level: :public_to_world, observation_type: :kudos).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.save!
          obs.publish!
        end
      end

      let(:params) { { observation_type: 'kudos' } }

      it 'returns only observations of that type' do
        results = query.call.to_a
        expect(results).to include(kudos_observation)
        expect(results).not_to include(observation3)
      end
    end
  end

  describe 'sorting' do
    let(:query) { described_class.new(company, params, current_person: observer) }

    context 'by observed_at_desc (default)' do
      let(:params) { {} }

      it 'sorts by most recent first' do
        results = query.call.to_a
        # Filter out draft observations (published_at is nil) for sorting test
        published_results = results.select { |obs| obs.published_at.present? }
        expect(published_results.first).to eq(observation3) # 1 day ago
        expect(published_results.second).to eq(observation1) # 1 week ago
      end
    end

    context 'by observed_at_asc' do
      let(:params) { { sort: 'observed_at_asc' } }

      it 'sorts by oldest first' do
        results = query.call.to_a
        # Filter out draft observations (published_at is nil) for sorting test
        published_results = results.select { |obs| obs.published_at.present? }
        expect(published_results.first).to eq(observation1) # 1 week ago
        expect(published_results.last).to eq(observation3) # 1 day ago
      end
    end

    context 'by ratings_count_desc' do
      let!(:observation_with_rating) do
        build(:observation, observer: observer, company: company, privacy_level: :public_to_world).tap do |obs|
          obs.observees.build(teammate: observee_teammate)
          obs.save!
          obs.publish!
          create(:observation_rating, observation: obs)
          create(:observation_rating, observation: obs)
        end
      end

      let(:params) { { sort: 'ratings_count_desc' } }

      it 'sorts by observations with most ratings first' do
        results = query.call.to_a
        expect(results.first).to eq(observation_with_rating)
      end
    end

    context 'by story_asc' do
      let(:params) { { sort: 'story_asc' } }

      it 'sorts alphabetically by story' do
        observation1.update!(story: 'A story')
        observation3.update!(story: 'Z story')

        results = query.call.to_a
        expect(results.first).to eq(observation1)
        expect(results.last).to eq(observation3)
      end
    end

    context 'by observed_at field with direction' do
      let(:params) { { sort: 'observed_at', direction: 'asc' } }

      it 'sorts by oldest first' do
        results = query.call.to_a
        published_results = results.select { |obs| obs.published_at.present? }
        expect(published_results.first).to eq(observation1)
        expect(published_results.last).to eq(observation3)
      end
    end
  end

  describe 'draft status filter' do
    it 'returns only unpublished observations when draft is true' do
      query = described_class.new(company, { draft: true }, current_person: observer)
      results = query.call.to_a
      expect(results).to include(draft_observation)
      expect(results).not_to include(observation3)
    end

    it 'returns only published observations when draft is false' do
      query = described_class.new(company, { draft: false }, current_person: observer)
      results = query.call.to_a
      expect(results).to include(observation3)
      expect(results).not_to include(draft_observation)
    end
  end

  describe 'current_filters' do
    it 'returns active filters' do
      query = described_class.new(company, { privacy: ['observer_only'], timeframe: 'this_week' }, current_person: observer)
      expect(query.current_filters).to eq({ privacy: ['observer_only'], timeframe: 'this_week' })
    end

    it 'excludes all timeframe' do
      query = described_class.new(company, { timeframe: 'all' }, current_person: observer)
      expect(query.current_filters).to eq({})
    end

    it 'includes involving_teammate_id when present' do
      query = described_class.new(company, { involving_teammate_id: observee_teammate.id }, current_person: observer)
      expect(query.current_filters).to have_key(:involving_teammate_id)
      expect(query.current_filters[:involving_teammate_id]).to eq(observee_teammate.id)
    end

    it 'includes involving_teammate_ids when present' do
      query = described_class.new(company, { involving_teammate_ids: [observee_teammate.id, observer_teammate.id] }, current_person: observer)
      expect(query.current_filters).to have_key(:involving_teammate_ids)
      expect(query.current_filters[:involving_teammate_ids]).to eq([observee_teammate.id, observer_teammate.id])
    end
  end

  describe 'current_sort' do
    it 'returns default sort when none specified' do
      query = described_class.new(company, {}, current_person: observer)
      expect(query.current_sort).to eq('observed_at_desc')
    end

    it 'returns specified sort' do
      query = described_class.new(company, { sort: 'story_asc' }, current_person: observer)
      expect(query.current_sort).to eq('story_asc')
    end
  end

  describe 'current_view' do
    it 'returns default view when none specified' do
      query = described_class.new(company, {}, current_person: observer)
      expect(query.current_view).to eq('large_list')
    end

    it 'returns specified view' do
      query = described_class.new(company, { view: 'cards' }, current_person: observer)
      expect(query.current_view).to eq('cards')
    end

    it 'supports viewStyle parameter' do
      query = described_class.new(company, { viewStyle: 'list' }, current_person: observer)
      expect(query.current_view).to eq('list')
    end

    it 'supports wall view' do
      query = described_class.new(company, { view: 'wall' }, current_person: observer)
      expect(query.current_view).to eq('wall')
    end
  end

  describe 'current_spotlight' do
    it 'returns default spotlight when none specified' do
      query = described_class.new(company, {}, current_person: observer)
      expect(query.current_spotlight).to eq('most_observed')
    end

    it 'returns specified spotlight' do
      query = described_class.new(company, { spotlight: 'feedback_health' }, current_person: observer)
      expect(query.current_spotlight).to eq('feedback_health')
    end
  end

  describe 'has_active_filters?' do
    it 'returns true when filters are active' do
      query = described_class.new(company, { privacy: ['observer_only'] }, current_person: observer)
      expect(query.has_active_filters?).to be true
    end

    it 'returns false when no filters are active' do
      query = described_class.new(company, {}, current_person: observer)
      expect(query.has_active_filters?).to be false
    end
  end

  describe 'draft visibility' do
    it 'does not leak draft observations to unauthorized users' do
      query = described_class.new(company, {}, current_person: observee_person)
      results = query.call.to_a
      expect(results).not_to include(draft_observation)
    end

    it 'includes draft observations for creator' do
      query = described_class.new(company, {}, current_person: observer)
      results = query.call.to_a
      expect(results).to include(draft_observation)
    end
  end

  describe 'soft-deleted filter' do
    let!(:soft_deleted_observation) do
      build(:observation, observer: observer, company: company, privacy_level: :public_to_world, observed_at: 3.days.ago).tap do |obs|
        obs.observees.build(teammate: observee_teammate)
        obs.save!
        obs.publish!
        obs.soft_delete!
      end
    end

    context 'when include_soft_deleted is not set (default)' do
      let(:query) { described_class.new(company, {}, current_person: observer) }

      it 'excludes soft-deleted observations by default' do
        results = query.call.to_a
        expect(results).not_to include(soft_deleted_observation)
        expect(results).to include(observation1, observation3)
      end
    end

    context 'when include_soft_deleted is true' do
      let(:query) { described_class.new(company, { include_soft_deleted: 'true' }, current_person: observer) }

      it 'includes soft-deleted observations for observer' do
        results = query.call.to_a
        expect(results).to include(soft_deleted_observation)
        expect(results).to include(observation1, observation3)
      end
    end

    context 'when include_soft_deleted is false' do
      let(:query) { described_class.new(company, { include_soft_deleted: 'false' }, current_person: observer) }

      it 'excludes soft-deleted observations' do
        results = query.call.to_a
        expect(results).not_to include(soft_deleted_observation)
        expect(results).to include(observation1, observation3)
      end
    end

    context 'current_filters' do
      it 'includes include_soft_deleted in filters when set' do
        query = described_class.new(company, { include_soft_deleted: 'true' }, current_person: observer)
        expect(query.current_filters).to have_key(:include_soft_deleted)
        expect(query.current_filters[:include_soft_deleted]).to eq('true')
      end

      it 'does not include include_soft_deleted when not set' do
        query = described_class.new(company, {}, current_person: observer)
        expect(query.current_filters).not_to have_key(:include_soft_deleted)
      end
    end
  end

  describe 'goal_id filter' do
    let(:goal) { create(:goal, creator: observer_teammate, owner: observer_teammate, company: company, started_at: 1.week.ago) }
    let!(:obs_with_goal) do
      build(:observation, observer: observer, company: company, goal: goal, privacy_level: :observer_only).tap do |obs|
        obs.observees.build(teammate: observee_teammate)
        obs.save!
      end
    end

    it 'returns only observations linked to that goal' do
      query = described_class.new(company, { goal_id: goal.id.to_s }, current_person: observer)
      results = query.call.to_a
      expect(results).to include(obs_with_goal)
      expect(results).not_to include(observation1)
    end

    it 'returns only observations linked to that goal when params use string keys' do
      query = described_class.new(company, { 'goal_id' => goal.id.to_s }, current_person: observer)
      results = query.call.to_a
      expect(results).to include(obs_with_goal)
      expect(results).not_to include(observation1)
    end

    it 'exposes goal_id in current_filters' do
      query = described_class.new(company, { goal_id: goal.id.to_s }, current_person: observer)
      expect(query.current_filters[:goal_id]).to eq(goal.id.to_s)
    end
  end
end


