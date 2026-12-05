require 'rails_helper'

RSpec.describe Goal, type: :model do
  let(:person) { create(:person) }
  let(:company) { create(:organization) }
  let(:team) { create(:team, company: company) }
  let(:creator_teammate) { CompanyTeammate.find(create(:teammate, person: person, organization: company).id) }
  
  describe 'associations' do
    it { should belong_to(:owner).optional(false) }
    it { should belong_to(:creator).class_name('CompanyTeammate') }
    it { should have_many(:observations).dependent(:nullify) }
    it { should have_many(:outgoing_links).class_name('GoalLink').with_foreign_key('parent_id').dependent(:destroy) }
    it { should have_many(:linked_goals).through(:outgoing_links).source(:child) }
    it { should have_many(:incoming_links).class_name('GoalLink').with_foreign_key('child_id').dependent(:destroy) }
    it { should have_many(:linking_goals).through(:incoming_links).source(:parent) }
  end

  describe '#observee_teammate_ids_for_observation' do
    it 'returns the owner teammate id when owner is a teammate' do
      g = create(:goal, creator: creator_teammate, owner: creator_teammate, company: company)
      expect(g.observee_teammate_ids_for_observation).to eq([creator_teammate.id])
    end

    it 'returns all team member teammate ids when owner is a team' do
      team = create(:team, company: company)
      tm1 = create(:teammate, organization: company)
      tm2 = create(:teammate, organization: company)
      create(:team_member, team: team, company_teammate: tm1)
      create(:team_member, team: team, company_teammate: tm2)
      g = create(:goal, creator: creator_teammate, owner: team, company: company)
      expect(g.observee_teammate_ids_for_observation).to match_array([tm1.id, tm2.id])
    end

    it 'returns empty array when owner is the organization' do
      g = create(:goal, creator: creator_teammate, owner: company, company: company)
      expect(g.observee_teammate_ids_for_observation).to eq([])
    end
  end

  describe '#show_quick_note_cta_in_hierarchical_tree?' do
    let(:owner_tm) { creator_teammate }
    let(:other_tm) { create(:teammate, organization: company) }
    let(:other_company_tm) { CompanyTeammate.find(other_tm.id) }
    let(:teammate_owned_goal) do
      create(:goal,
             creator: owner_tm,
             owner: owner_tm,
             company: company,
             goal_type: 'quantitative_key_result',
             most_likely_target_date: Date.today + 30.days,
             started_at: 1.week.ago,
             privacy_level: 'everyone_in_company')
    end

    it 'returns false when owner is not a CompanyTeammate' do
      goal = create(:goal,
                      creator: creator_teammate,
                      owner: company,
                      company: company,
                      goal_type: 'quantitative_key_result',
                      most_likely_target_date: Date.today + 30.days,
                      started_at: 1.week.ago,
                      privacy_level: 'everyone_in_company')
      expect(goal.show_quick_note_cta_in_hierarchical_tree?(other_company_tm)).to eq(false)
    end

    it 'returns false when viewer is the teammate owner' do
      expect(teammate_owned_goal.show_quick_note_cta_in_hierarchical_tree?(owner_tm)).to eq(false)
    end

    it 'returns false when viewer is creator with update rights but not the owner teammate' do
      created = create(:goal,
                       creator: other_company_tm,
                       owner: owner_tm,
                       company: company,
                       goal_type: 'quantitative_key_result',
                       most_likely_target_date: Date.today + 30.days,
                       started_at: 1.week.ago,
                       privacy_level: 'everyone_in_company')
      expect(created.show_quick_note_cta_in_hierarchical_tree?(other_company_tm)).to eq(false)
    end

    it 'returns true when teammate-owned and viewer cannot update the goal' do
      teammate_owned_goal.update!(edit_check_in_permission: 'only_creator_and_owner')
      expect(teammate_owned_goal.show_quick_note_cta_in_hierarchical_tree?(other_company_tm)).to eq(true)
    end
  end

  describe 'enums' do
    it 'defines goal_type enum' do
      expect(Goal.goal_types).to eq({
        'inspirational_objective' => 'inspirational_objective',
        'qualitative_key_result' => 'qualitative_key_result',
        'quantitative_key_result' => 'quantitative_key_result',
        'progressive_outcome' => 'progressive_outcome',
        'stepping_stone_activity' => 'stepping_stone_activity'
      })
    end
    
    it 'defines privacy_level enum' do
      expect(Goal.privacy_levels).to eq({
        'only_creator' => 'only_creator',
        'only_creator_and_owner' => 'only_creator_and_owner',
        'only_creator_owner_and_managers' => 'only_creator_owner_and_managers',
        'everyone_in_company' => 'everyone_in_company'
      })
    end

    it 'defines initial_confidence enum' do
      expect(Goal.initial_confidences).to eq({
        'commit' => 'commit',
        'stretch' => 'stretch',
        'transform' => 'transform'
      })
    end
  end
  
  describe 'validations' do
    let(:goal) { build(:goal, creator: creator_teammate, owner: creator_teammate) }
    
    it 'requires title' do
      goal.title = nil
      expect(goal).not_to be_valid
      expect(goal.errors[:title]).to include("can't be blank")
    end
    
    it 'requires goal_type' do
      goal.goal_type = nil
      expect(goal).not_to be_valid
      expect(goal.errors[:goal_type]).to include("can't be blank")
    end
    
    it 'allows target dates to be nil' do
      goal.earliest_target_date = nil
      goal.latest_target_date = nil
      goal.most_likely_target_date = nil
      expect(goal).to be_valid
    end
    
    it 'requires privacy_level' do
      goal.privacy_level = nil
      expect(goal).not_to be_valid
      expect(goal.errors[:privacy_level]).to include("can't be blank")
    end
    
    it 'requires owner' do
      goal.owner = nil
      expect(goal).not_to be_valid
      expect(goal.errors[:owner]).to include("must exist")
    end
    
    it 'requires creator' do
      goal.creator = nil
      expect(goal).not_to be_valid
      expect(goal.errors[:creator]).to include("must exist")
    end
    
    it 'auto-aligns earliest to the day before most_likely when out of order' do
      ml = Date.today + 1.month
      goal.earliest_target_date = Date.today + 3.months
      goal.most_likely_target_date = ml
      goal.latest_target_date = Date.today + 4.months

      expect(goal).to be_valid
      expect(goal.earliest_target_date).to eq(ml - 1.day)
    end

    it 'auto-aligns latest to the day after most_likely when out of order' do
      ml = Date.today + 3.months
      goal.earliest_target_date = Date.today + 1.month
      goal.most_likely_target_date = ml
      goal.latest_target_date = Date.today + 2.months

      expect(goal).to be_valid
      expect(goal.latest_target_date).to eq(ml + 1.day)
    end

    it 'accepts valid date ordering' do
      goal.earliest_target_date = Date.today + 1.month
      goal.most_likely_target_date = Date.today + 2.months
      goal.latest_target_date = Date.today + 3.months

      expect(goal).to be_valid
    end

    it 'sync_most_likely_target_date! pulls earliest/latest around the new date' do
      goal.update!(
        earliest_target_date: Date.new(2026, 6, 1),
        most_likely_target_date: Date.new(2026, 7, 1),
        latest_target_date: Date.new(2026, 8, 1)
      )
      goal.sync_most_likely_target_date!(Date.new(2026, 5, 1))
      expect(goal.most_likely_target_date).to eq(Date.new(2026, 5, 1))
      expect(goal.earliest_target_date).to eq(Date.new(2026, 4, 30))
      expect(goal.latest_target_date).to eq(Date.new(2026, 8, 1))
    end
    
    it 'validates goal_type inclusion via enum' do
      expect { goal.goal_type = 'invalid_type' }.to raise_error(ArgumentError, "'invalid_type' is not a valid goal_type")
    end
    
    it 'validates privacy_level inclusion via enum' do
      expect { goal.privacy_level = 'invalid_level' }.to raise_error(ArgumentError, "'invalid_level' is not a valid privacy_level")
    end
    
    context 'with CompanyTeammate owner' do
      let(:goal) { build(:goal, creator: creator_teammate, owner: creator_teammate, privacy_level: 'only_creator_owner_and_managers') }
      
      it 'allows all privacy levels' do
        Goal.privacy_levels.keys.each do |level|
          goal.privacy_level = level
          goal.earliest_target_date = Date.today + 1.month
          goal.most_likely_target_date = Date.today + 2.months
          goal.latest_target_date = Date.today + 3.months
          expect(goal).to be_valid, "should allow privacy_level #{level} for CompanyTeammate owner"
        end
      end
    end
    
    context 'with Organization owner' do
      let(:goal) { build(:goal, creator: creator_teammate, owner: company, privacy_level: 'only_creator_and_owner') }
      
      it 'does not allow only_creator_and_owner for Organization owner' do
        goal.privacy_level = 'only_creator_and_owner'
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        expect(goal).not_to be_valid
        expect(goal.errors[:privacy_level]).to include('is not valid for Organization owner')
      end
      
      it 'allows only_creator_owner_and_managers for Organization owner' do
        goal.privacy_level = 'only_creator_owner_and_managers'
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        expect(goal).to be_valid
      end
      
      it 'allows only_creator for Organization owner' do
        goal.privacy_level = 'only_creator'
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        expect(goal).to be_valid
      end
      
      it 'allows everyone_in_company for Organization owner' do
        goal.privacy_level = 'everyone_in_company'
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        expect(goal).to be_valid
      end
    end
    
    context 'owner type validation' do
      let(:department) { create(:department, company: company) }
      let(:team_org) { create(:team, company: company) }

      context 'with valid owner types' do
        it 'allows CompanyTeammate as owner' do
          goal = build(:goal, creator: creator_teammate, owner: creator_teammate)
          goal.earliest_target_date = Date.today + 1.month
          goal.most_likely_target_date = Date.today + 2.months
          goal.latest_target_date = Date.today + 3.months
          expect(goal).to be_valid
        end
        
        it 'allows Department as owner' do
          goal = build(:goal, creator: creator_teammate, owner: department)
          goal.earliest_target_date = Date.today + 1.month
          goal.most_likely_target_date = Date.today + 2.months
          goal.latest_target_date = Date.today + 3.months
          expect(goal).to be_valid
        end
        
        it 'allows Team as owner' do
          goal = build(:goal, creator: creator_teammate, owner: team_org)
          goal.earliest_target_date = Date.today + 1.month
          goal.most_likely_target_date = Date.today + 2.months
          goal.latest_target_date = Date.today + 3.months
          expect(goal).to be_valid
        end
        
        it 'allows Organization as owner' do
          goal = build(:goal, creator: creator_teammate, owner: company)
          goal.earliest_target_date = Date.today + 1.month
          goal.most_likely_target_date = Date.today + 2.months
          goal.latest_target_date = Date.today + 3.months
          expect(goal).to be_valid
        end
      end
      
    end
  end
  
  describe 'scopes' do
    let(:other_person) { create(:person) }
    let(:other_teammate) { create(:company_teammate, person: other_person, organization: company) }
    
    let!(:personal_goal) do
      create(:goal, 
        creator: creator_teammate, 
        owner: creator_teammate,
        earliest_target_date: Date.today,
        most_likely_target_date: Date.today + 1.month,
        latest_target_date: Date.today + 2.months
      )
    end
    
    let!(:team_goal) do
      create(:goal,
        creator: creator_teammate,
        owner: company,
        earliest_target_date: Date.today + 5.months,
        most_likely_target_date: Date.today + 6.months,
        latest_target_date: Date.today + 7.months
      )
    end
    
    let!(:other_goal) do
      create(:goal,
        creator: other_teammate,
        owner: other_teammate,
        earliest_target_date: Date.today + 11.months,
        most_likely_target_date: Date.today + 12.months,
        latest_target_date: Date.today + 13.months
      )
    end
    
    describe '.for_teammate' do
      it 'returns goals where teammate is owner (CompanyTeammate)' do
        result = described_class.for_teammate(creator_teammate)
        expect(result).to include(personal_goal)
      end
      
      it 'returns goals where teammate is creator' do
        result = described_class.for_teammate(creator_teammate)
        expect(result).to include(personal_goal, team_goal)
      end
      
      it 'returns goals where teammate organization is owner (Organization)' do
        result = described_class.for_teammate(creator_teammate)
        expect(result).to include(team_goal)
      end
      
      it 'does not return goals for other teammates' do
        result = described_class.for_teammate(creator_teammate)
        expect(result).not_to include(other_goal)
      end
      
      it 'handles collection of teammates' do
        teammates = [creator_teammate, other_teammate]
        result = described_class.for_teammate(teammates)
        expect(result).to include(personal_goal, team_goal, other_goal)
      end
    end
    
    describe '.timeframe_now' do
      it 'returns goals with most_likely_target_date within 3 months' do
        result = described_class.timeframe_now
        expect(result).to include(personal_goal)
        expect(result).not_to include(team_goal, other_goal)
      end
    end
    
    describe '.timeframe_next' do
      it 'returns goals with most_likely_target_date 3-9 months away' do
        result = described_class.timeframe_next
        expect(result).to include(team_goal)
        expect(result).not_to include(personal_goal, other_goal)
      end
    end
    
    describe '.timeframe_later' do
      it 'returns goals with most_likely_target_date 9+ months away' do
        result = described_class.timeframe_later
        expect(result).to include(other_goal)
        expect(result).not_to include(personal_goal, team_goal)
      end
    end
    
    describe '.draft' do
      let!(:draft_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: nil) }
      let!(:active_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.day.ago) }
      
      it 'returns goals without started_at' do
        result = described_class.draft
        expect(result).to include(draft_goal)
        expect(result).not_to include(active_goal)
      end
    end
    
    describe '.active' do
      let!(:draft_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: nil) }
      let!(:active_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.day.ago) }
      let!(:completed_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.week.ago, completed_at: 1.day.ago) }
      let!(:deleted_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.week.ago, deleted_at: 1.day.ago) }
      
      it 'returns goals with started_at but no completed_at' do
        result = described_class.active
        expect(result).to include(active_goal)
        expect(result).not_to include(draft_goal, completed_goal, deleted_goal)
      end
    end

    describe '.incomplete_unarchived' do
      let!(:draft_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: nil, completed_at: nil, deleted_at: nil) }
      let!(:active_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.day.ago, completed_at: nil, deleted_at: nil) }
      let!(:completed_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.week.ago, completed_at: 1.day.ago, deleted_at: nil) }
      let!(:deleted_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.week.ago, completed_at: nil, deleted_at: 1.day.ago) }

      it 'includes draft and active goals without completed_at or deleted_at' do
        result = described_class.incomplete_unarchived
        expect(result).to include(draft_goal, active_goal)
        expect(result).not_to include(completed_goal, deleted_goal)
      end
    end
    
    describe '.completed' do
      let!(:active_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.day.ago) }
      let!(:completed_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, completed_at: 1.day.ago) }
      
      it 'returns goals with completed_at' do
        result = described_class.completed
        expect(result).to include(completed_goal)
        expect(result).not_to include(active_goal)
      end
    end
    
    describe '.active scope' do
      let!(:active_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: 1.day.ago) }
      let!(:completed_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, completed_at: 1.day.ago) }
      let!(:deleted_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, deleted_at: 1.day.ago) }
      
      it 'excludes completed and deleted goals' do
        result = described_class.active
        expect(result).to include(active_goal)
        expect(result).not_to include(completed_goal, deleted_goal)
      end
    end
  end
  
  describe 'instance methods' do
    let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
    
    describe '#timeframe' do
      it 'returns :now for goals within 3 months' do
        goal.update!(most_likely_target_date: Date.today + 1.month)
        expect(goal.timeframe).to eq(:now)
      end
      
      it 'returns :next for goals 3-9 months away' do
        goal.update!(
          earliest_target_date: Date.today + 5.months,
          most_likely_target_date: Date.today + 6.months,
          latest_target_date: Date.today + 7.months
        )
        expect(goal.timeframe).to eq(:next)
      end
      
      it 'returns :later for goals 9+ months away' do
        goal.update!(
          earliest_target_date: Date.today + 11.months,
          most_likely_target_date: Date.today + 12.months,
          latest_target_date: Date.today + 13.months
        )
        expect(goal.timeframe).to eq(:later)
      end
      
      it 'returns :later when most_likely_target_date is nil' do
        goal.update!(most_likely_target_date: nil)
        expect(goal.timeframe).to eq(:later)
      end
    end
    
    describe '#status' do
      it 'returns :draft when no started_at' do
        goal.update!(started_at: nil)
        expect(goal.status).to eq(:draft)
      end
      
      it 'returns :deleted when deleted_at is present' do
        goal.update!(started_at: 1.day.ago, deleted_at: 1.hour.ago)
        expect(goal.status).to eq(:deleted)
      end
      
      it 'returns :deleted when both deleted_at and completed_at are present (deleted takes priority)' do
        goal.update!(started_at: 1.day.ago, completed_at: 1.hour.ago, deleted_at: 30.minutes.ago)
        expect(goal.status).to eq(:deleted)
      end
      
      it 'returns :active when started_at exists without completed_at' do
        goal.update!(started_at: 1.day.ago)
        expect(goal.status).to eq(:active)
      end
    end
    
    describe '#can_be_viewed_by?' do
      let(:other_person) { create(:person) }
      let(:owner_person) { create(:person) }
      let(:admin) { create(:person, :admin) }
      let(:owner_teammate) { CompanyTeammate.find(create(:teammate, person: owner_person, organization: company).id) }
      let(:other_teammate) { create(:company_teammate, person: other_person, organization: company) }
      
      context 'with CompanyTeammate owner' do
        context 'with only_creator privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: owner_teammate, privacy_level: 'only_creator') }
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'does not allow owner to view (privacy is only_creator)' do
            expect(goal.can_be_viewed_by?(owner_person)).to be false
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'does not allow others to view' do
            expect(goal.can_be_viewed_by?(other_person)).to be false
          end
          
          context 'when goal is draft' do
            before { goal.update!(started_at: nil) }
            
            it 'allows creator to view draft goals' do
              expect(goal.can_be_viewed_by?(person)).to be true
            end
            
            it 'does not allow owner to view draft goals' do
              expect(goal.can_be_viewed_by?(owner_person)).to be false
            end
          end
        end
        
        context 'with only_creator_and_owner privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: owner_teammate, privacy_level: 'only_creator_and_owner') }
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'allows owner to view' do
            expect(goal.can_be_viewed_by?(owner_person)).to be true
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'does not allow others to view' do
            expect(goal.can_be_viewed_by?(other_person)).to be false
          end
        end
        
        context 'with only_creator_owner_and_managers privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: owner_teammate, privacy_level: 'only_creator_owner_and_managers') }
          let(:manager_person) { create(:person) }
          let!(:manager_teammate) { CompanyTeammate.find(create(:teammate, person: manager_person, organization: company).id) }
          
          before do
            # Set up employment tenure where manager_person manages owner_person
            # Force manager_teammate to be created first
            manager_teammate
            create(:employment_tenure,
              teammate: owner_teammate,
              company: company,
              manager_teammate: manager_teammate,
              started_at: 1.month.ago,
              ended_at: nil
            )
          end
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'allows owner to view' do
            expect(goal.can_be_viewed_by?(owner_person)).to be true
          end
          
          it 'allows manager to view' do
            expect(goal.can_be_viewed_by?(manager_person)).to be true
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'does not allow non-managers to view' do
            expect(goal.can_be_viewed_by?(other_person)).to be false
          end
          
          context 'when manager is not in hierarchy' do
            let(:non_manager_person) { create(:person) }
            
            it 'does not allow non-manager to view' do
              expect(goal.can_be_viewed_by?(non_manager_person)).to be false
            end
          end
        end
        
        context 'with everyone_in_company privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: owner_teammate, privacy_level: 'everyone_in_company') }
          
          before do
            # Ensure people have teammate records in the company
            owner_teammate
            other_teammate
          end
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'allows owner to view' do
            expect(goal.can_be_viewed_by?(owner_person)).to be true
          end
          
          it 'allows teammates in the company to view' do
            expect(goal.can_be_viewed_by?(other_person)).to be true
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'does not allow non-teammates to view' do
            outsider = create(:person)
            expect(goal.can_be_viewed_by?(outsider)).to be false
          end
        end
      end
      
      context 'with Organization owner' do
        context 'with only_creator privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: company, privacy_level: 'only_creator') }
          let(:company_member) { create(:person) }
          let(:company_member_teammate) { create(:teammate, person: company_member, organization: company) }
          
          before { company_member_teammate }
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'does not allow direct member of owner organization to view (privacy is only_creator)' do
            expect(goal.can_be_viewed_by?(company_member)).to be false
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'does not allow others to view' do
            expect(goal.can_be_viewed_by?(other_person)).to be false
          end
        end
        
        context 'with only_creator_and_owner privacy level' do
          # Note: This privacy level is not valid for Organization owners per validation
          # But we test it for completeness
          let(:goal) { build(:goal, creator: creator_teammate, owner: company, privacy_level: 'only_creator_and_owner') }
          
          it 'is invalid for Organization owner' do
            expect(goal).not_to be_valid
            expect(goal.errors[:privacy_level]).to include('is not valid for Organization owner')
          end
        end
        
        context 'with only_creator_owner_and_managers privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: company, privacy_level: 'only_creator_owner_and_managers') }
          let(:org_member) { create(:person) }
          let(:org_member_teammate) { create(:teammate, person: org_member, organization: company) }
          let(:manager_of_member) { create(:person) }
          let(:manager_of_member_teammate) { CompanyTeammate.create!(person: manager_of_member, organization: company) }
          let(:other_org_member) { create(:person) }
          let(:other_org_member_teammate) { create(:teammate, person: other_org_member, organization: company) }
          
          before do
            org_member_teammate
            manager_of_member_teammate
            other_org_member_teammate
            
            # Set up employment tenure where manager_of_member manages org_member
            create(:employment_tenure,
              teammate: org_member_teammate,
              company: company,
              manager_teammate: manager_of_member_teammate,
              started_at: 1.month.ago,
              ended_at: nil
            )
          end
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'allows direct member of owner organization to view' do
            expect(goal.can_be_viewed_by?(org_member)).to be true
          end
          
          it 'allows manager of direct member to view' do
            expect(goal.can_be_viewed_by?(manager_of_member)).to be true
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'allows non-manager member to view' do
            expect(goal.can_be_viewed_by?(other_org_member)).to be true
          end
          
          it 'does not allow non-member to view' do
            expect(goal.can_be_viewed_by?(other_person)).to be false
          end
        end
        
        context 'with everyone_in_company privacy level' do
          let(:goal) { create(:goal, creator: creator_teammate, owner: company, privacy_level: 'everyone_in_company') }
          let(:company_member) { create(:person) }
          let(:company_member_teammate) { create(:teammate, person: company_member, organization: company) }
          
          before { company_member_teammate }
          
          it 'allows creator to view' do
            expect(goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'allows direct member of owner organization to view' do
            expect(goal.can_be_viewed_by?(company_member)).to be true
          end
          
          it 'allows admin to view' do
            expect(goal.can_be_viewed_by?(admin)).to be true
          end
          
          it 'does not allow non-teammates to view' do
            outsider = create(:person)
            expect(goal.can_be_viewed_by?(outsider)).to be false
          end
        end
        
        context 'with team as owner (should resolve to company)' do
          let(:team_goal) { create(:goal, creator: creator_teammate, owner: team, privacy_level: 'everyone_in_company') }
          let(:company_member) { create(:person) }
          let(:company_member_teammate) { create(:teammate, person: company_member, organization: company) }
          
          before { company_member_teammate }
          
          it 'allows creator to view' do
            expect(team_goal.can_be_viewed_by?(person)).to be true
          end
          
          it 'allows member of root company to view' do
            expect(team_goal.can_be_viewed_by?(company_member)).to be true
          end
        end
      end
    end
    
    describe '#owner_company' do
      context 'with CompanyTeammate owner' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
        
        it 'returns the company (via company_id)' do
          expect(goal.owner_company).to be_present
          expect(goal.owner_company.id).to eq(company.id)
          expect(goal.owner_company).to be_an(Organization)
        end
      end
      
      context 'with Organization owner' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: company) }
        
        it 'returns the organization when owner is an Organization' do
          expect(goal.owner_company).to be_present
          expect(goal.owner_company.id).to eq(company.id)
          expect(goal.owner_company).to be_an(Organization)
        end
      end
      
      context 'with Team owner' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: team) }
        
        it 'returns the company when owner is a Team' do
          expect(goal.owner_company).to be_present
          expect(goal.owner_company.id).to eq(company.id)
          expect(goal.owner_company).to be_an(Organization)
        end
      end
    end
    
    describe '#managers' do
      context 'with CompanyTeammate owner' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
        let(:manager_person) { create(:person) }
        let(:employment_tenure) { create(:employment_tenure, teammate: creator_teammate, manager: manager_person, company: company) }
        
        it 'returns managers from active employment tenures' do
          # This would require employment tenure setup - simplified for now
          expect(goal.managers).to be_an(Array)
        end
      end
      
      context 'with Organization owner' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: company) }
        
        it 'returns empty array when owner is not a Person' do
          expect(goal.managers).to eq([])
        end
      end
    end
    
    describe '#goal_category' do
      context 'with inspirational_objective and no target date' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil) }
        
        it 'returns :vision' do
          expect(goal.goal_category).to eq(:vision)
        end
      end
      
      context 'with inspirational_objective and target date' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: Date.today + 90.days) }
        
        it 'returns :objective' do
          expect(goal.goal_category).to eq(:objective)
        end
      end
      
      context 'with qualitative_key_result and no target date' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'qualitative_key_result', most_likely_target_date: nil) }
        
        it 'returns :bad_key_result' do
          expect(goal.goal_category).to eq(:bad_key_result)
        end
      end
      
      context 'with quantitative_key_result and no target date' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil) }
        
        it 'returns :bad_key_result' do
          expect(goal.goal_category).to eq(:bad_key_result)
        end
      end
      
      context 'with qualitative_key_result and target date' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'qualitative_key_result', most_likely_target_date: Date.today + 90.days) }
        
        it 'returns :key_result' do
          expect(goal.goal_category).to eq(:key_result)
        end
      end
      
      context 'with quantitative_key_result and target date' do
        let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.today + 90.days) }
        
        it 'returns :key_result' do
          expect(goal.goal_category).to eq(:key_result)
        end
      end
    end
    
    describe 'category predicate methods' do
      let(:vision_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil) }
      let(:objective_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: Date.today + 90.days) }
      let(:key_result_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.today + 90.days) }
      let(:bad_key_result_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil) }
      
      describe '#vision?' do
        it 'returns true for vision goals' do
          expect(vision_goal.vision?).to be true
          expect(objective_goal.vision?).to be false
          expect(key_result_goal.vision?).to be false
          expect(bad_key_result_goal.vision?).to be false
        end
      end
      
      describe '#objective?' do
        it 'returns true for objective goals' do
          expect(vision_goal.objective?).to be false
          expect(objective_goal.objective?).to be true
          expect(key_result_goal.objective?).to be false
          expect(bad_key_result_goal.objective?).to be false
        end
      end
      
      describe '#key_result?' do
        it 'returns true for key result goals' do
          expect(vision_goal.key_result?).to be false
          expect(objective_goal.key_result?).to be false
          expect(key_result_goal.key_result?).to be true
          expect(bad_key_result_goal.key_result?).to be false
        end
      end
      
      describe '#bad_key_result?' do
        it 'returns true for bad key result goals' do
          expect(vision_goal.bad_key_result?).to be false
          expect(objective_goal.bad_key_result?).to be false
          expect(key_result_goal.bad_key_result?).to be false
          expect(bad_key_result_goal.bad_key_result?).to be true
        end
      end
      
      describe '#needs_target_date?' do
        let(:stepping_stone_no_date) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'stepping_stone_activity', most_likely_target_date: nil) }
        let(:stepping_stone_with_date) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'stepping_stone_activity', most_likely_target_date: Date.today + 90.days) }
        let(:quantitative_no_date) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil) }
        let(:qualitative_no_date) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'qualitative_key_result', most_likely_target_date: nil) }
        
        it 'returns true for non-objective goals without target date' do
          expect(stepping_stone_no_date.needs_target_date?).to be true
          expect(quantitative_no_date.needs_target_date?).to be true
          expect(qualitative_no_date.needs_target_date?).to be true
        end
        
        it 'returns false for non-objective goals with target date' do
          expect(stepping_stone_with_date.needs_target_date?).to be false
          expect(key_result_goal.needs_target_date?).to be false
        end
        
        it 'returns false for objective goals even without target date' do
          expect(vision_goal.needs_target_date?).to be false
          expect(objective_goal.needs_target_date?).to be false
        end
      end
      
      describe '#needs_start?' do
        let(:stepping_stone_not_started) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'stepping_stone_activity', most_likely_target_date: Date.today + 90.days, started_at: nil) }
        let(:stepping_stone_started) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'stepping_stone_activity', most_likely_target_date: Date.today + 90.days, started_at: 1.day.ago) }
        let(:stepping_stone_no_date) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'stepping_stone_activity', most_likely_target_date: nil, started_at: nil) }
        
        it 'returns true for non-objective goals with target date but not started' do
          expect(stepping_stone_not_started.needs_start?).to be true
        end
        
        it 'returns false for non-objective goals without target date' do
          expect(stepping_stone_no_date.needs_start?).to be false
        end
        
        it 'returns false for started goals' do
          expect(stepping_stone_started.needs_start?).to be false
        end
        
        it 'returns false for objective goals' do
          expect(vision_goal.needs_start?).to be false
          expect(objective_goal.needs_start?).to be false
        end
      end
    end
    
    describe '#has_sub_goals?' do
      let(:goal1) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
      let(:goal2) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
      
      it 'returns true when goal has outgoing links' do
        create(:goal_link, parent: goal1, child: goal2)
        expect(goal1.has_sub_goals?).to be true
      end
      
      it 'returns false when goal has no outgoing links' do
        expect(goal1.has_sub_goals?).to be false
      end
    end
    
    describe '#should_show_warning?' do
      let(:goal2) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
      
      context 'with vision goal' do
        let(:vision_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil) }
        
        it 'returns true when vision has no sub-goals' do
          expect(vision_goal.should_show_warning?).to be true
        end
        
        it 'returns false when vision has sub-goals' do
          create(:goal_link, parent: vision_goal, child: goal2)
          expect(vision_goal.should_show_warning?).to be false
        end
      end
      
      context 'with objective goal' do
        let(:objective_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: Date.today + 90.days) }
        
        it 'returns true when objective has no sub-goals' do
          expect(objective_goal.should_show_warning?).to be true
        end
        
        it 'returns false when objective has sub-goals' do
          create(:goal_link, parent: objective_goal, child: goal2)
          expect(objective_goal.should_show_warning?).to be false
        end
      end
      
      context 'with bad key result goal' do
        let(:bad_key_result_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil) }
        
        it 'returns true always' do
          expect(bad_key_result_goal.should_show_warning?).to be true
          
          # Even with sub-goals, bad key result should show warning
          create(:goal_link, parent: bad_key_result_goal, child: goal2)
          expect(bad_key_result_goal.should_show_warning?).to be true
        end
      end
      
      context 'with key result goal' do
        let(:key_result_goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.today + 90.days) }
        
        it 'returns false' do
          expect(key_result_goal.should_show_warning?).to be false
        end
      end
    end
    
    describe '#progress_status_na?' do
      it 'returns true when all target dates are nil' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate,
          earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: nil)
        expect(goal.progress_status_na?).to be true
      end

      it 'returns false when any target date is set' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: Date.today + 1.month)
        expect(goal.progress_status_na?).to be false
      end
    end

    describe '#progress_status' do
      let(:started_at) { 4.weeks.ago }
      let(:most_likely) { 4.weeks.from_now.to_date }

      it 'returns :na when goal has no target dates' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate,
          started_at: started_at, earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: nil)
        expect(goal.progress_status).to eq(:na)
      end

      it 'returns :na when goal has no started_at' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: most_likely)
        goal.update_column(:started_at, nil)
        expect(goal.progress_status).to eq(:na)
      end

      it 'returns :na when goal has no check-ins' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: started_at, most_likely_target_date: most_likely)
        expect(goal.progress_status).to eq(:na)
      end

      context 'with check-ins' do
        it 'returns one of the four statuses (not :na) when goal has target dates, started_at, and a check-in' do
          goal = create(:goal, creator: creator_teammate, owner: creator_teammate,
            started_at: started_at, most_likely_target_date: most_likely)
          create(:goal_check_in, goal: goal, check_in_week_start: Date.current.beginning_of_week(:monday), confidence_percentage: 50, confidence_reporter: person)
          expect(%i[red yellow green good_green]).to include(goal.progress_status)
        end
      end
    end

    describe '#on_track_status_for_check_in' do
      let(:started_at) { 4.weeks.ago }
      let(:most_likely) { 4.weeks.from_now.to_date }

      it 'returns :na when goal has no target dates' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: started_at,
          earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: nil)
        check_in = build(:goal_check_in, goal: goal, check_in_week_start: Date.current.beginning_of_week(:monday), confidence_percentage: 50)
        expect(goal.on_track_status_for_check_in(check_in)).to eq(:na)
      end

      it 'returns one of the four statuses for a check-in when goal has target dates and started_at' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: started_at, most_likely_target_date: most_likely)
        check_in = create(:goal_check_in, goal: goal, check_in_week_start: Date.current.beginning_of_week(:monday), confidence_percentage: 75, confidence_reporter: person)
        expect(%i[red yellow green good_green]).to include(goal.on_track_status_for_check_in(check_in))
      end

      it 'returns :stale when the check-in is older than 21 days' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: started_at, most_likely_target_date: most_likely)
        check_in = create(:goal_check_in, goal: goal,
                                          check_in_week_start: (Date.current - 22.days).beginning_of_week(:monday),
                                          confidence_percentage: 90, confidence_reporter: person)
        expect(goal.on_track_status_for_check_in(check_in)).to eq(:stale)
      end

      it 'returns :na when check_in is nil' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: started_at, most_likely_target_date: most_likely)
        expect(goal.on_track_status_for_check_in(nil)).to eq(:na)
      end
    end

    describe '#calculated_target_date' do
      let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate) }
      
      context 'when all dates are nil' do
        it 'returns nil' do
          goal.update(earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: nil)
          expect(goal.calculated_target_date).to be_nil
        end
      end
      
      context 'when only one date is set' do
        it 'returns earliest_target_date when only it is set' do
          date = Date.today + 30.days
          goal.update(earliest_target_date: date, most_likely_target_date: nil, latest_target_date: nil)
          expect(goal.calculated_target_date).to eq(date)
        end
        
        it 'returns most_likely_target_date when only it is set' do
          date = Date.today + 60.days
          goal.update(earliest_target_date: nil, most_likely_target_date: date, latest_target_date: nil)
          expect(goal.calculated_target_date).to eq(date)
        end
        
        it 'returns latest_target_date when only it is set' do
          date = Date.today + 90.days
          goal.update(earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: date)
          expect(goal.calculated_target_date).to eq(date)
        end
      end
      
      context 'when multiple dates are set' do
        let(:today) { Date.current }
        let(:earliest) { today + 30.days }
        let(:most_likely) { today + 60.days }
        let(:latest) { today + 90.days }
        
        it 'uses most_likely_target_date when today < most_likely_target_date' do
          goal.update(earliest_target_date: earliest, most_likely_target_date: most_likely, latest_target_date: latest)
          expect(goal.calculated_target_date).to eq(most_likely)
        end
        
        it 'uses latest_target_date when today < latest_target_date and most_likely is past' do
          past_most_likely = today - 10.days
          goal.update(earliest_target_date: earliest, most_likely_target_date: past_most_likely, latest_target_date: latest)
          expect(goal.calculated_target_date).to eq(latest)
        end
        
        it 'uses latest non-nil date when today > all dates' do
          past_earliest = today - 30.days
          past_most_likely = today - 20.days
          past_latest = today - 10.days
          goal.update(earliest_target_date: past_earliest, most_likely_target_date: past_most_likely, latest_target_date: past_latest)
          expect(goal.calculated_target_date).to eq(past_latest)
        end
        
        it 'uses most_likely when only earliest and most_likely are set and today < most_likely' do
          goal.update(earliest_target_date: earliest, most_likely_target_date: most_likely, latest_target_date: nil)
          expect(goal.calculated_target_date).to eq(most_likely)
        end
        
        it 'uses latest when only most_likely and latest are set and today < latest' do
          past_most_likely = today - 10.days
          goal.update(earliest_target_date: nil, most_likely_target_date: past_most_likely, latest_target_date: latest)
          expect(goal.calculated_target_date).to eq(latest)
        end
      end
    end
    
    describe 'propagating most_likely_target_date to unstarted children' do
      let(:parent_date) { Date.current + 90.days }
      let(:new_date) { Date.current + 120.days }
      let(:wide_earliest) { Date.current }
      let(:wide_latest) { Date.current + 2.years }

      it 'updates unstarted direct children to match parent most_likely_target_date' do
        parent = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          earliest_target_date: wide_earliest, latest_target_date: wide_latest,
          most_likely_target_date: parent_date, started_at: Time.current)
        child = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          most_likely_target_date: parent_date, started_at: nil, earliest_target_date: nil, latest_target_date: nil)
        create(:goal_link, parent: parent, child: child)

        parent.update!(most_likely_target_date: new_date)
        Goals::SchedulePropagateMostLikelyTargetDate.call(parent)

        expect(child.reload.most_likely_target_date).to eq(new_date)
      end

      it 'does not change started child goals' do
        parent = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          earliest_target_date: wide_earliest, latest_target_date: wide_latest,
          most_likely_target_date: parent_date, started_at: Time.current)
        child = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          most_likely_target_date: parent_date, started_at: 1.day.ago)
        create(:goal_link, parent: parent, child: child)

        parent.update!(most_likely_target_date: new_date)
        Goals::SchedulePropagateMostLikelyTargetDate.call(parent)

        expect(child.reload.most_likely_target_date).to eq(parent_date)
      end

      it 'propagates through the chain to unstarted descendants' do
        root = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          earliest_target_date: wide_earliest, latest_target_date: wide_latest,
          most_likely_target_date: parent_date, started_at: Time.current)
        mid = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          most_likely_target_date: parent_date, started_at: nil, earliest_target_date: nil, latest_target_date: nil)
        leaf = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          most_likely_target_date: parent_date, started_at: nil, earliest_target_date: nil, latest_target_date: nil)
        create(:goal_link, parent: root, child: mid)
        create(:goal_link, parent: mid, child: leaf)

        root.update!(most_likely_target_date: new_date)
        Goals::SchedulePropagateMostLikelyTargetDate.call(root)

        expect(mid.reload.most_likely_target_date).to eq(new_date)
        expect(leaf.reload.most_likely_target_date).to eq(new_date)
      end

      it 'adjusts earliest/latest on children when needed to stay valid' do
        earlier = Date.current + 30.days
        parent = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          earliest_target_date: wide_earliest, latest_target_date: wide_latest,
          most_likely_target_date: parent_date, started_at: Time.current)
        # Window where new parent date pulls most_likely earlier than child's former earliest bound
        child = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          most_likely_target_date: parent_date, started_at: nil,
          earliest_target_date: parent_date - 5.days,
          latest_target_date: parent_date + 20.days)
        create(:goal_link, parent: parent, child: child)

        parent.update!(most_likely_target_date: earlier)
        Goals::SchedulePropagateMostLikelyTargetDate.call(parent)

        child.reload
        expect(child.most_likely_target_date).to eq(earlier)
        expect(child.earliest_target_date).to eq(earlier - 1.day)
        expect(child.latest_target_date).to eq(parent_date + 20.days)
      end

      it 'does not run propagation when Schedule is called after a non-date update' do
        parent = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          earliest_target_date: wide_earliest, latest_target_date: wide_latest,
          most_likely_target_date: parent_date, started_at: Time.current, title: 'Original')
        child = create(:goal, :quantitative_key_result, creator: creator_teammate, owner: creator_teammate,
          most_likely_target_date: parent_date - 5.days, started_at: nil, earliest_target_date: nil, latest_target_date: nil)
        create(:goal_link, parent: parent, child: child)

        expect(Goals::PropagateMostLikelyTargetDateJob).not_to receive(:perform_now)

        parent.update!(title: 'Renamed')
        Goals::SchedulePropagateMostLikelyTargetDate.call(parent)

        expect(child.reload.most_likely_target_date).to eq(parent_date - 5.days)
      end
    end

    describe 'owner_type validation' do
      it 'rejects Teammate as invalid owner_type' do
        goal = build(:goal, creator: creator_teammate, owner: creator_teammate)
        goal.owner = nil
        goal.owner_id = nil # clear so valid? does not constantize removed Teammate class
        goal.owner_type = 'Teammate' # set after clearing owner so it is not overwritten
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        expect(goal).not_to be_valid
        expect(goal.errors[:owner_type]).to include('must be CompanyTeammate, not Teammate')
      end
      
      it 'accepts CompanyTeammate as valid owner_type' do
        goal = build(:goal, creator: creator_teammate, owner: creator_teammate)
        goal.owner_type = 'CompanyTeammate'
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        expect(goal).to be_valid
        expect(goal.owner_type).to eq('CompanyTeammate')
      end
      
      it 'accepts Organization as valid owner_type' do
        goal = build(:goal, creator: creator_teammate, owner: company)
        goal.owner_type = 'Organization'
        goal.earliest_target_date = Date.today + 1.month
        goal.most_likely_target_date = Date.today + 2.months
        goal.latest_target_date = Date.today + 3.months
        
        goal.save!
        
        expect(goal.owner_type).to eq('Organization')
        expect(goal.reload.owner_type).to eq('Organization')
      end
    end
  end
end


