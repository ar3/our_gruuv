require 'rails_helper'

RSpec.describe SomethingInterestingQueryService do
  let(:company) { create(:organization) }
  let(:viewer_person) { create(:person) }
  let(:viewer) { create(:company_teammate, person: viewer_person, organization: company) }
  let(:since) { 2.days.ago }

  subject(:service) { described_class.new(teammate: viewer, since: since) }

  def make_old(record)
    record.update_column(:updated_at, 3.days.ago)
    record
  end

  describe '#goals_updated_by_those_i_serve' do
    let(:report) { create(:company_teammate, organization: company) }
    let!(:tenure) { create(:employment_tenure, company_teammate: report, company: company, manager: viewer) }

    it 'includes recently updated goals owned by direct reports' do
      goal = create(:goal, owner: report, creator: report, company: company)

      results = service.goals_updated_by_those_i_serve

      expect(results.map { |a| a.goal }).to include(goal)
    end

    it 'excludes goals not updated since the baseline' do
      goal = create(:goal, owner: report, creator: report, company: company)
      make_old(goal)

      expect(service.goals_updated_by_those_i_serve.map(&:goal)).not_to include(goal)
    end

    it 'includes stale goals that got a new check-in from someone else' do
      goal = create(:goal, owner: report, creator: report, company: company)
      check_in = create(:goal_check_in, goal: goal, confidence_reporter: report.person)
      make_old(goal)

      results = service.goals_updated_by_those_i_serve
      activity = results.find { |a| a.goal == goal }

      expect(activity).to be_present
      expect(activity.new_check_ins).to eq([check_in])
      expect(activity.record_updated).to be(false)
    end

    it 'excludes goals whose only new check-in came from the viewer' do
      goal = create(:goal, owner: report, creator: report, company: company)
      create(:goal_check_in, goal: goal, confidence_reporter: viewer_person)
      make_old(goal)

      expect(service.goals_updated_by_those_i_serve.map(&:goal)).not_to include(goal)
    end

    it 'excludes goals owned by teammates the viewer does not manage' do
      stranger = create(:company_teammate, organization: company)
      goal = create(:goal, owner: stranger, creator: stranger, company: company)

      expect(service.goals_updated_by_those_i_serve.map(&:goal)).not_to include(goal)
    end

    it 'excludes goals the viewer cannot see' do
      goal = create(:goal, owner: report, creator: report, company: company, privacy_level: 'only_creator')

      expect(service.goals_updated_by_those_i_serve.map(&:goal)).not_to include(goal)
    end

    it 'excludes goal record updates attributable only to the viewer via PaperTrail' do
      goal = create(:goal, owner: report, creator: report, company: company)
      PaperTrail::Version.where(item_type: 'Goal', item_id: goal.id).delete_all
      PaperTrail::Version.create!(item_type: 'Goal', item_id: goal.id, event: 'update', whodunnit: viewer.id.to_s, created_at: 1.hour.ago)

      expect(service.goals_updated_by_those_i_serve.map(&:goal)).not_to include(goal)
    end

    it 'includes goal record updates attributed to someone else via PaperTrail' do
      goal = create(:goal, owner: report, creator: report, company: company)
      PaperTrail::Version.create!(item_type: 'Goal', item_id: goal.id, event: 'update', whodunnit: report.id.to_s, created_at: 1.hour.ago)

      expect(service.goals_updated_by_those_i_serve.map(&:goal)).to include(goal)
    end
  end

  describe '#goals_updated_on_my_teams' do
    let(:team) { create(:team, company: company) }
    let(:creator) { create(:company_teammate, organization: company) }

    before { create(:team_member, team: team, company_teammate: viewer) }

    it 'includes recently updated goals owned by teams the viewer is on' do
      goal = create(:goal, owner: team, creator: creator, company: company, privacy_level: 'everyone_in_company')

      expect(service.goals_updated_on_my_teams.map(&:goal)).to include(goal)
    end

    it 'excludes goals owned by other teams' do
      other_team = create(:team, company: company)
      goal = create(:goal, owner: other_team, creator: creator, company: company, privacy_level: 'everyone_in_company')

      expect(service.goals_updated_on_my_teams.map(&:goal)).not_to include(goal)
    end
  end

  describe '#assignments_updated' do
    it 'includes recently updated assignments the viewer holds via active tenure' do
      assignment = create(:assignment, company: company)
      create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)

      expect(service.assignments_updated).to include(assignment)
    end

    it 'excludes held assignments not updated since the baseline' do
      assignment = create(:assignment, company: company)
      create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)
      make_old(assignment)

      expect(service.assignments_updated).not_to include(assignment)
    end

    it 'includes recently updated assignments on the viewer position' do
      employment = create(:employment_tenure, company_teammate: viewer, company: company)
      assignment = create(:assignment, company: company)
      create(:position_assignment, position: employment.position, assignment: assignment)

      expect(service.assignments_updated).to include(assignment)
    end

    it 'excludes assignments the viewer is not connected to' do
      assignment = create(:assignment, company: company)

      expect(service.assignments_updated).not_to include(assignment)
    end

    it 'excludes assignments from ended tenures' do
      assignment = create(:assignment, company: company)
      create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20, started_at: 1.month.ago, ended_at: 1.week.ago)

      expect(service.assignments_updated).not_to include(assignment)
    end

    it 'excludes assignment updates attributable only to the viewer via PaperTrail' do
      assignment = create(:assignment, company: company)
      create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)
      PaperTrail::Version.where(item_type: 'Assignment', item_id: assignment.id).delete_all
      PaperTrail::Version.create!(item_type: 'Assignment', item_id: assignment.id, event: 'update', whodunnit: viewer.id.to_s, created_at: 1.hour.ago)

      expect(service.assignments_updated).not_to include(assignment)
    end
  end

  describe '#abilities_updated' do
    it 'includes recently updated abilities attached to held assignments' do
      assignment = create(:assignment, company: company)
      create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)
      ability = create(:ability, company: company)
      create(:assignment_ability, assignment: assignment, ability: ability)

      expect(service.abilities_updated).to include(ability)
    end

    it 'includes recently updated abilities where the viewer has a milestone' do
      ability = create(:ability, company: company)
      create(:teammate_milestone, company_teammate: viewer, ability: ability)

      expect(service.abilities_updated).to include(ability)
    end

    it 'excludes abilities the viewer is not connected to' do
      ability = create(:ability, company: company)

      expect(service.abilities_updated).not_to include(ability)
    end

    it 'excludes connected abilities not updated since the baseline' do
      ability = create(:ability, company: company)
      create(:teammate_milestone, company_teammate: viewer, ability: ability)
      make_old(ability)

      expect(service.abilities_updated).not_to include(ability)
    end
  end

  describe 'observation sections' do
    let(:report) { create(:company_teammate, organization: company) }
    let(:observer_person) { create(:person) }
    let!(:tenure) { create(:employment_tenure, company_teammate: report, company: company, manager: viewer) }

    def observation_about(teammate, observer:, published_at: 1.hour.ago, privacy_level: :observed_and_managers)
      observation = create(:observation, observer: observer, company: company, published_at: published_at, privacy_level: privacy_level)
      observation.observees.destroy_all
      observation.observees.create!(teammate: teammate)
      observation
    end

    describe '#observations_about_those_i_serve' do
      it 'includes recently published observations about direct reports' do
        observation = observation_about(report, observer: observer_person)

        expect(service.observations_about_those_i_serve).to include(observation)
      end

      it 'excludes observations published before the baseline' do
        observation = observation_about(report, observer: observer_person, published_at: 3.days.ago)

        expect(service.observations_about_those_i_serve).not_to include(observation)
      end

      it 'excludes observations made by the viewer' do
        observation = observation_about(report, observer: viewer_person)

        expect(service.observations_about_those_i_serve).not_to include(observation)
      end

      it 'excludes unpublished observations' do
        observation = observation_about(report, observer: observer_person, published_at: nil)

        expect(service.observations_about_those_i_serve).not_to include(observation)
      end

      it 'excludes observations the viewer cannot see' do
        observation = observation_about(report, observer: observer_person, privacy_level: :observed_only)

        expect(service.observations_about_those_i_serve).not_to include(observation)
      end
    end

    describe '#observations_about_me' do
      it 'includes recently published observations about the viewer' do
        observation = observation_about(viewer, observer: observer_person, privacy_level: :observed_only)

        expect(service.observations_about_me).to include(observation)
      end

      it 'excludes observations about other people' do
        observation = observation_about(report, observer: observer_person, privacy_level: :observed_only)

        expect(service.observations_about_me).not_to include(observation)
      end
    end

    describe '#observation_comments' do
      it 'includes comments on observations where the viewer is an observee' do
        observation = observation_about(viewer, observer: observer_person, privacy_level: :observed_only)
        comment = create(:comment, organization: company, creator: observer_person, commentable: observation, body: 'Clarifying question')

        expect(service.observation_comments).to include(comment)
      end

      it 'includes comments on observations the viewer authored' do
        observation = observation_about(report, observer: viewer_person, privacy_level: :public_to_company)
        commenter = create(:person)
        create(:company_teammate, person: commenter, organization: company)
        comment = create(:comment, organization: company, creator: commenter, commentable: observation)

        expect(service.observation_comments).to include(comment)
      end

      it 'includes comments when the viewer previously commented' do
        other = create(:company_teammate, organization: company)
        observation = observation_about(other, observer: observer_person, privacy_level: :public_to_company)
        create(:comment, organization: company, creator: viewer_person, commentable: observation, body: 'I was here')
        later = create(:comment, organization: company, creator: observer_person, commentable: observation, body: 'Follow-up')

        expect(service.observation_comments).to include(later)
      end

      it 'excludes the viewer\'s own comments' do
        observation = observation_about(viewer, observer: observer_person, privacy_level: :observed_only)
        comment = create(:comment, organization: company, creator: viewer_person, commentable: observation)

        expect(service.observation_comments).not_to include(comment)
      end

      it 'excludes comments before the baseline' do
        observation = observation_about(viewer, observer: observer_person, privacy_level: :observed_only)
        comment = create(:comment, organization: company, creator: observer_person, commentable: observation)
        comment.update_column(:created_at, 3.days.ago)

        expect(service.observation_comments).not_to include(comment)
      end
    end

    describe '#block_comments' do
      let(:document) { create(:document, :with_text_block, organization: company, owner: viewer) }
      let(:block) { document.blocks.first }

      it 'includes comments on blocks of documents the viewer owns' do
        commenter = create(:person)
        create(:company_teammate, person: commenter, organization: company)
        comment = create(:comment, organization: company, creator: commenter, commentable: block, body: 'Owner ping')

        expect(service.block_comments).to include(comment)
      end

      it 'includes comments when the viewer previously commented on the block' do
        other = create(:company_teammate, organization: company)
        other_doc = create(:document, :with_text_block, organization: company, owner: other)
        other_block = other_doc.blocks.first
        create(:comment, organization: company, creator: viewer_person, commentable: other_block, body: 'I was here')
        later = create(:comment, organization: company, creator: other.person, commentable: other_block, body: 'Follow-up')

        expect(service.block_comments).to include(later)
      end

      it 'excludes the viewer\'s own comments' do
        comment = create(:comment, organization: company, creator: viewer_person, commentable: block)

        expect(service.block_comments).not_to include(comment)
      end
    end
  end

  describe '#total_count' do
    it 'sums all sections' do
      report = create(:company_teammate, organization: company)
      create(:employment_tenure, company_teammate: report, company: company, manager: viewer)
      create(:goal, owner: report, creator: report, company: company)

      assignment = create(:assignment, company: company)
      create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)

      expect(service.total_count).to eq(2)
    end

    it 'returns zero when nothing has happened' do
      expect(service.total_count).to eq(0)
    end
  end

  describe 'check-in Warning day sections' do
    let(:offset) { EngagementHealth::Thresholds.required_clarity_healthy_within_days + 1 }

    def finalize_assignment_check_in!(teammate:, assignment:, completed_at:)
      check_in = create(:assignment_check_in, :officially_completed, teammate: teammate, assignment: assignment)
      check_in.update_column(:official_check_in_completed_at, completed_at)
      check_in
    end

    def finalize_position_check_in!(teammate:, employment_tenure:, completed_at:)
      check_in = create(:position_check_in, :closed, teammate: teammate, employment_tenure: employment_tenure)
      check_in.update_column(:official_check_in_completed_at, completed_at)
      check_in
    end

    def finalize_aspiration_check_in!(teammate:, aspiration:, completed_at:)
      check_in = create(:aspiration_check_in, :finalized, teammate: teammate, aspiration: aspiration)
      check_in.update_column(:official_check_in_completed_at, completed_at)
      check_in
    end

    describe '#check_in_warnings_for_me' do
      it 'includes an active assignment that reached Warning in the window' do
        assignment = create(:assignment, company: company)
        create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)
        finalize_assignment_check_in!(teammate: viewer, assignment: assignment, completed_at: offset.days.ago)

        events = service.check_in_warnings_for_me

        expect(events.map(&:entity)).to include(assignment)
        expect(events.first.entity_type).to eq('Assignment')
      end

      it 'includes position and value check-ins that reached Warning in the window' do
        employment = create(:employment_tenure, company_teammate: viewer, company: company)
        aspiration = create(:aspiration, company: company)
        finalize_position_check_in!(
          teammate: viewer,
          employment_tenure: employment,
          completed_at: offset.days.ago
        )
        finalize_aspiration_check_in!(
          teammate: viewer,
          aspiration: aspiration,
          completed_at: offset.days.ago
        )

        events = service.check_in_warnings_for_me

        expect(events.map(&:entity_type)).to include('Position', 'Aspiration')
        expect(events.map(&:entity)).to include(employment.position, aspiration)
      end

      it 'excludes items still within the healthy window' do
        assignment = create(:assignment, company: company)
        create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)
        finalize_assignment_check_in!(teammate: viewer, assignment: assignment, completed_at: 30.days.ago)

        expect(service.check_in_warnings_for_me.map(&:entity)).not_to include(assignment)
      end

      it 'excludes Warning days before the since baseline' do
        assignment = create(:assignment, company: company)
        create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)
        finalize_assignment_check_in!(
          teammate: viewer,
          assignment: assignment,
          completed_at: (offset + 10).days.ago
        )

        expect(service.check_in_warnings_for_me.map(&:entity)).not_to include(assignment)
      end

      it 'excludes never-finalized assignments (grace Warning path)' do
        assignment = create(:assignment, company: company)
        create(:assignment_tenure, teammate: viewer, assignment: assignment, anticipated_energy_percentage: 20)

        expect(service.check_in_warnings_for_me).to be_empty
      end

      it 'excludes ended assignment tenures' do
        assignment = create(:assignment, company: company)
        create(
          :assignment_tenure,
          teammate: viewer,
          assignment: assignment,
          anticipated_energy_percentage: 20,
          started_at: 1.year.ago,
          ended_at: 1.week.ago
        )
        finalize_assignment_check_in!(teammate: viewer, assignment: assignment, completed_at: offset.days.ago)

        expect(service.check_in_warnings_for_me.map(&:entity)).not_to include(assignment)
      end
    end

    describe '#check_in_warnings_for_those_i_serve' do
      let(:report) { create(:company_teammate, organization: company) }

      before { create(:employment_tenure, company_teammate: report, company: company, manager: viewer) }

      it 'includes Warning days for direct reports' do
        assignment = create(:assignment, company: company)
        create(:assignment_tenure, teammate: report, assignment: assignment, anticipated_energy_percentage: 40)
        finalize_assignment_check_in!(teammate: report, assignment: assignment, completed_at: offset.days.ago)

        events = service.check_in_warnings_for_those_i_serve

        expect(events.map(&:entity)).to include(assignment)
        expect(events.first.subject_teammate).to eq(report)
      end

      it 'excludes Warning days for people the viewer does not manage' do
        stranger = create(:company_teammate, organization: company)
        assignment = create(:assignment, company: company)
        create(:assignment_tenure, teammate: stranger, assignment: assignment, anticipated_energy_percentage: 40)
        finalize_assignment_check_in!(teammate: stranger, assignment: assignment, completed_at: offset.days.ago)

        expect(service.check_in_warnings_for_those_i_serve.map(&:entity)).not_to include(assignment)
      end
    end
  end

  describe 'focus_teammate:' do
    let(:report_a) { create(:company_teammate, organization: company) }
    let(:report_b) { create(:company_teammate, organization: company) }
    let(:observer_person) { create(:person) }
    let(:focused) do
      described_class.new(teammate: viewer, since: since, focus_teammate: report_a)
    end

    def observation_about(teammate, observer:, published_at: 1.hour.ago, privacy_level: :observed_and_managers)
      observation = create(:observation, observer: observer, company: company, published_at: published_at, privacy_level: privacy_level)
      observation.observees.destroy_all
      observation.observees.create!(teammate: teammate)
      observation
    end

    before do
      create(:employment_tenure, company_teammate: report_a, company: company, manager: viewer)
      create(:employment_tenure, company_teammate: report_b, company: company, manager: viewer)
    end

    it 'limits goals to the focused direct report' do
      goal_a = create(:goal, owner: report_a, creator: report_a, company: company)
      goal_b = create(:goal, owner: report_b, creator: report_b, company: company)

      expect(focused.goals_updated_by_those_i_serve.map(&:goal)).to include(goal_a)
      expect(focused.goals_updated_by_those_i_serve.map(&:goal)).not_to include(goal_b)
    end

    it 'limits observations to the focused direct report' do
      obs_a = observation_about(report_a, observer: observer_person)
      obs_b = observation_about(report_b, observer: observer_person)

      expect(focused.observations_about_those_i_serve).to include(obs_a)
      expect(focused.observations_about_those_i_serve).not_to include(obs_b)
    end

    it 'returns nothing when focus_teammate is not a direct report' do
      stranger = create(:company_teammate, organization: company)
      create(:goal, owner: stranger, creator: stranger, company: company)
      scoped = described_class.new(teammate: viewer, since: since, focus_teammate: stranger)

      expect(scoped.goals_updated_by_those_i_serve).to be_empty
    end
  end
end
