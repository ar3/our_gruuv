require 'rails_helper'

RSpec.describe GoalsHelper, type: :helper do
  let(:person) { create(:person) }
  let(:company) { create(:organization, :company) }
  let(:creator_teammate) { create(:company_teammate, person: person, organization: company) }
  
  describe '#goal_category_label' do
    it 'returns "Vision" for vision goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil)
      expect(helper.goal_category_label(goal)).to eq('Vision')
    end
    
    it 'returns "Objective" for objective goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: Date.today + 90.days)
      expect(helper.goal_category_label(goal)).to eq('Objective')
    end
    
    it 'returns "Key Result" for key result goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.today + 90.days)
      expect(helper.goal_category_label(goal)).to eq('Key Result')
    end
    
    it 'returns "Bad Key Result" for bad key result goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil)
      expect(helper.goal_category_label(goal)).to eq('Bad Key Result')
    end
    
    it 'falls back to goal_type.humanize for unknown categories' do
      goal = double(goal_category: :unknown)
      allow(goal).to receive(:goal_type).and_return('some_type')
      
      # humanize will return "Some type" not "Some Type"
      expect(helper.goal_category_label(goal)).to eq('Some type')
    end
  end
  
  describe '#goal_category_badge_class' do
    it 'returns "bg-info" for vision goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil)
      expect(helper.goal_category_badge_class(goal)).to eq('bg-info')
    end
    
    it 'returns "bg-primary" for objective goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: Date.today + 90.days)
      expect(helper.goal_category_badge_class(goal)).to eq('bg-primary')
    end
    
    it 'returns "bg-success" for key result goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.today + 90.days)
      expect(helper.goal_category_badge_class(goal)).to eq('bg-success')
    end
    
    it 'returns "bg-danger" for bad key result goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil)
      expect(helper.goal_category_badge_class(goal)).to eq('bg-danger')
    end
    
    it 'returns "bg-secondary" for unknown categories' do
      goal = double(goal_category: :unknown)
      expect(helper.goal_category_badge_class(goal)).to eq('bg-secondary')
    end
  end
  
  describe '#goal_warning_class' do
    it 'returns "table-danger" for goals that should show warning' do
      vision_goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil)
      expect(helper.goal_warning_class(vision_goal)).to eq('table-danger')
      
      objective_goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: Date.today + 90.days)
      expect(helper.goal_warning_class(objective_goal)).to eq('table-danger')
      
      bad_key_result_goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: nil)
      expect(helper.goal_warning_class(bad_key_result_goal)).to eq('table-danger')
    end
    
    it 'returns empty string for goals that should not show warning' do
      goal2 = create(:goal, creator: creator_teammate, owner: creator_teammate)
      vision_goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'inspirational_objective', most_likely_target_date: nil)
      create(:goal_link, parent: vision_goal, child: goal2)
      
      expect(helper.goal_warning_class(vision_goal)).to eq('')
      
      key_result_goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.today + 90.days)
      expect(helper.goal_warning_class(key_result_goal)).to eq('')
    end
  end
  
  describe '#goal_owner_display_name' do
    it 'returns person display name for CompanyTeammate owner' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
      expect(helper.goal_owner_display_name(goal)).to eq(person.display_name)
    end

    it 'returns organization display name for Organization owner' do
      goal = create(:goal, creator: creator_teammate, owner: company, privacy_level: 'everyone_in_company')
      expect(helper.goal_owner_display_name(goal)).to eq(company.display_name)
    end

    it 'returns "Unknown" when owner is nil' do
      goal = build(:goal, creator: creator_teammate, owner: nil)
      expect(helper.goal_owner_display_name(goal)).to eq('Unknown')
    end

    context 'with department owner' do
      let(:department) { create(:department, company: company, name: 'Engineering') }

      it 'returns department display name' do
        goal = create(:goal, creator: creator_teammate, owner: department, privacy_level: 'everyone_in_company')
        expect(helper.goal_owner_display_name(goal)).to eq(department.display_name)
      end
    end
  end

  describe '#goal_show_breadcrumb_crumbs' do
    it 'prepends Grow by Goals and uses casual name for teammate-owned goals' do
      person.update!(preferred_name: 'Sam', first_name: 'Samantha', last_name: 'Jones')
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, title: 'Ship it')
      casual = person.reload.casual_name

      crumbs = helper.goal_show_breadcrumb_crumbs(company, goal)

      expect(crumbs.map { |c| c[:label] }).to eq(
        ["#{casual} Grow by Goals", "#{casual} Goals", "Ship it"]
      )
      expect(crumbs[0][:url]).to eq(helper.my_growth_goals_organization_company_teammate_path(company, creator_teammate))
      expect(crumbs[1][:url]).to include("owner_id=CompanyTeammate_#{creator_teammate.id}")
      expect(crumbs[1][:url]).not_to include("view=")
      expect(crumbs[2][:url]).to be_nil
    end

    it 'does not add Grow by Goals for organization-owned goals' do
      goal = create(:goal, creator: creator_teammate, owner: company, privacy_level: 'everyone_in_company', title: 'Company OKR')

      crumbs = helper.goal_show_breadcrumb_crumbs(company, goal)

      expect(crumbs.map { |c| c[:label] }).to eq(["#{company.display_name} Goals", "Company OKR"])
    end
  end

  describe '#goal_prompt_association_display' do
    before { allow(helper).to receive(:company_label_for).with('reflection', 'Reflection').and_return('Reflection') }

    it 'returns nil when goal has no prompt_goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
      expect(helper.goal_prompt_association_display(goal)).to be_nil
    end

    it 'returns "In reflection: <template title>" when goal is associated to one prompt' do
      template = create(:prompt_template, :available, company: company, title: 'Weekly Check-in')
      prompt = create(:prompt, :open, company_teammate: creator_teammate, prompt_template: template)
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
      PromptGoal.create!(prompt: prompt, goal: goal)
      expect(helper.goal_prompt_association_display(goal)).to eq('In reflection: Weekly Check-in')
    end

    it 'returns comma-separated template titles when goal is associated to multiple prompts' do
      template1 = create(:prompt_template, :available, company: company, title: 'Weekly')
      template2 = create(:prompt_template, :available, company: company, title: 'Monthly')
      prompt1 = create(:prompt, :open, company_teammate: creator_teammate, prompt_template: template1)
      prompt2 = create(:prompt, :open, company_teammate: creator_teammate, prompt_template: template2)
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
      PromptGoal.create!(prompt: prompt1, goal: goal)
      PromptGoal.create!(prompt: prompt2, goal: goal)
      result = helper.goal_prompt_association_display(goal)
      expect(result).to include('Weekly')
      expect(result).to include('Monthly')
      expect(result).to start_with('In reflection: ')
    end
  end

  describe '#goal_index_view_style_label' do
    it 'returns friendly labels for classic and Highcharts styles' do
      expect(helper.goal_index_view_style_label('hc-networkgraph')).to eq('HC Network graph')
      expect(helper.goal_index_view_style_label('hierarchical-collapsible-hidden-checks')).to include('hidden checks')
      expect(helper.goal_index_view_style_label('confidence_hierarchy')).to eq('Confidence hierarchy')
      expect(helper.goal_index_view_style_valid?('confidence_hierarchy_scaled')).to be false
    end
  end

  describe '#goal_index_view_style_groups' do
    it 'features confidence hierarchy and hidden-checks first, then the rest' do
      groups = helper.goal_index_view_style_groups
      featured = groups.first
      more = groups.second

      expect(featured.first).to be_nil
      expect(featured.last).to eq(%w[confidence_hierarchy paned_quick_view spreadsheet hierarchical-collapsible-hidden-checks])
      expect(more.first).to eq('More views')
      expect(more.last.first).to eq('table')
      expect(more.last).to include('table', 'hierarchical-collapsible')
      expect(more.last).not_to include('confidence_hierarchy', 'confidence_hierarchy_scaled', 'hierarchical-collapsible-hidden-checks', 'paned_quick_view', 'spreadsheet')
    end
  end

  describe '#goal_soft_status' do
    let(:organization) { company }

    it 'returns a Draft chip for unstarted goals' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: nil)
      soft = helper.goal_soft_status(goal, organization: organization)

      expect(soft[:kind]).to eq(:draft)
      expect(soft[:label]).to eq('Draft')
      expect(soft[:path]).to eq(helper.organization_goal_path(organization, goal))
    end

    it 'returns an on-track chip linked to check-in when a check-in is present' do
      goal = create(
        :goal,
        creator: creator_teammate,
        owner: creator_teammate,
        started_at: 1.week.ago,
        most_likely_target_date: Date.current + 2.weeks,
        earliest_target_date: Date.current,
        latest_target_date: Date.current + 4.weeks
      )
      check_in = create(
        :goal_check_in,
        goal: goal,
        confidence_percentage: 80,
        check_in_week_start: Date.current.beginning_of_week(:monday),
        confidence_reporter: person
      )

      soft = helper.goal_soft_status(goal, organization: organization, check_in: check_in)
      expect(soft).to be_present
      expect(soft[:kind]).to eq(:on_track)
      expect(soft[:path]).to include('#check-in')
      expect(soft[:label]).to be_present
    end

    it 'returns a completion chip for completed goals' do
      goal = create(
        :goal,
        creator: creator_teammate,
        owner: creator_teammate,
        started_at: 2.weeks.ago,
        completed_at: Time.current,
        most_likely_target_date: Date.current + 1.week
      )
      check_in = create(
        :goal_check_in,
        goal: goal,
        confidence_percentage: 100,
        check_in_week_start: Date.current.beginning_of_week(:monday),
        confidence_reporter: person
      )

      soft = helper.goal_soft_status(goal, organization: organization, check_in: check_in)
      expect(soft[:kind]).to eq(:completed)
      expect(soft[:label]).to eq('Hit')
    end
  end

  describe '#confidence_percentage_options' do
    it 'returns 0% done first, then active 5–95%, then 100% done options' do
      options = helper.confidence_percentage_options

      expect(options).to be_an(Array)
      expect(options.length).to eq(22) # 0, 5..95 step 5, 100, 100_late

      expect(options.first[0]).to include("I'm calling this done (0%)")
      expect(options.first[0]).to include('Learnings')
      expect(options.first[1]).to eq(0)
      expect(options[1]).to eq(["I'm 5% confident it will be hit by that date", 5])
      expect(options[19]).to eq(["I'm 95% confident it will be hit by that date", 95])

      values = options.map { |opt| opt[1] }
      expect(values[1, 19]).to all(be_a(Integer))
      expect(values[1, 19]).to all(be_between(5, 95))
      expect(values).to include(0, 100, GoalsHelper::CONFIDENCE_TERMINAL_HIT_LATE)

      expect(options[-2][0]).to include('on time')
      expect(options[-1][0]).to include('took longer')
      expect(options[-1][1]).to eq(GoalsHelper::CONFIDENCE_TERMINAL_HIT_LATE)
    end

    it 'returns active percentages in ascending order after the 0% option' do
      options = helper.confidence_percentage_options
      active_values = options[1, 19].map { |opt| opt[1] }

      expect(active_values).to eq(active_values.sort)
    end

    it 'appends OG3 advance options when the goal can progress to a next aim' do
      goal = create(
        :goal,
        creator: creator_teammate,
        owner: creator_teammate,
        company: company,
        goal_type: 'progressive_outcome',
        outcome_baseline: 50,
        outcome_commit: 60,
        outcome_stretch: 70,
        outcome_transform: 80,
        outcome_unit: '%',
        progressive_current_aim: 'commit',
        started_at: 1.week.ago
      )

      options = helper.confidence_percentage_options(goal: goal)
      values = options.map { |opt| opt[1] }

      expect(values).to include(
        GoalsHelper::CONFIDENCE_TERMINAL_HIT_ADVANCE,
        GoalsHelper::CONFIDENCE_TERMINAL_HIT_LATE_ADVANCE
      )
      expect(options[-2][0]).to include('advance the OG3 ladder to Stretch')
      expect(options[-1][0]).to include('advance the OG3 ladder to Stretch')
    end
  end

  describe '#selected_confidence_percentage_option' do
    let(:goal) { create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: Date.current - 1.week) }

    it 'returns 100_late when completed after the most likely target date' do
      goal.update!(completed_at: Time.current)
      check_in = build(:goal_check_in, goal: goal, confidence_percentage: 100)

      expect(helper.selected_confidence_percentage_option(goal, check_in)).to eq(GoalsHelper::CONFIDENCE_TERMINAL_HIT_LATE)
    end

    it 'returns 100 when completed on or before the most likely target date' do
      goal.update!(most_likely_target_date: Date.current + 1.week, completed_at: Time.current)
      check_in = build(:goal_check_in, goal: goal, confidence_percentage: 100)

      expect(helper.selected_confidence_percentage_option(goal, check_in)).to eq(100)
    end
  end

  describe '#goal_index_due_phrase' do
    it 'returns "no due date" when goal has no target dates' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: nil)
      expect(helper.goal_index_due_phrase(goal)).to eq('no due date')
    end

    it 'returns "due today" when most_likely_target_date is today' do
      today = Date.current
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: today, earliest_target_date: today, latest_target_date: today)
      expect(helper.goal_index_due_phrase(goal)).to eq('due today')
    end

    it 'returns "due in X" for future date' do
      future = 2.weeks.from_now.to_date
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: future, earliest_target_date: future, latest_target_date: future)
      expect(helper.goal_index_due_phrase(goal)).to match(/\Adue in \d+ (day|days|week|weeks|month|months)\z/)
    end

    it 'returns "due X ago" for past date' do
      past = 2.weeks.ago.to_date
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: past, earliest_target_date: past - 1.week, latest_target_date: past)
      expect(helper.goal_index_due_phrase(goal)).to start_with('due ').and end_with(' ago')
    end
  end

  describe '#goal_primary_target_date_label' do
    it 'returns "most likely" when calculated_target_date is most_likely_target_date' do
      d = 1.month.from_now.to_date
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: d, earliest_target_date: d - 1.week, latest_target_date: d + 1.week)
      expect(helper.goal_primary_target_date_label(goal)).to eq('most likely')
    end

    it 'returns "earliest" when only earliest_target_date is set' do
      d = 1.month.from_now.to_date
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, earliest_target_date: d, most_likely_target_date: nil, latest_target_date: nil)
      expect(helper.goal_primary_target_date_label(goal)).to eq('earliest')
    end

    it 'returns "latest" when calculated_target_date comes from latest_target_date' do
      past = 1.day.ago.to_date
      future = 1.month.from_now.to_date
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: past, earliest_target_date: past - 1.week, latest_target_date: future)
      expect(helper.goal_primary_target_date_label(goal)).to eq('latest')
    end

    it 'returns nil when goal has no target dates' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, earliest_target_date: nil, most_likely_target_date: nil, latest_target_date: nil)
      expect(helper.goal_primary_target_date_label(goal)).to be_nil
    end
  end

  describe '#goal_index_info_sentence' do
    it 'includes status, goal type, and due phrase for active goal' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, goal_type: 'quantitative_key_result', most_likely_target_date: Date.current + 30, started_at: 1.day.ago)
      result = helper.goal_index_info_sentence(goal)
      expect(result).to be_html_safe
      expect(result).to include('Active')
      expect(result).to include('Key Result')
      expect(result).to include('due in')
    end

    it 'wraps draft status in warning styling with icon' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, started_at: nil)
      result = helper.goal_index_info_sentence(goal)
      expect(result).to include('text-warning')
      expect(result).to include('bi-exclamation-triangle')
      expect(result).to include('Draft')
    end

    it 'includes "no due date" when goal has no target date' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: nil, earliest_target_date: nil, latest_target_date: nil)
      result = helper.goal_index_info_sentence(goal)
      expect(result).to include('no due date')
    end

    it 'adds popover with earliest, most likely, latest dates when goal has due date' do
      goal = create(:goal, creator: creator_teammate, owner: creator_teammate, most_likely_target_date: 1.month.from_now.to_date, earliest_target_date: 2.weeks.from_now.to_date, latest_target_date: 2.months.from_now.to_date)
      result = helper.goal_index_info_sentence(goal)
      expect(result).to include('data-bs-toggle="popover"')
      expect(result).to include('data-bs-trigger="hover"')
      expect(result).to include('Earliest:')
      expect(result).to include('Most Likely:')
      expect(result).to include('Latest:')
    end
  end

  describe '#goal_owner_image' do
    context 'with CompanyTeammate owner' do
      it 'returns div with initials when no profile image' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
        result = helper.goal_owner_image(goal, size: 48)
        
        expect(result).to include('rounded-circle')
        expect(result).to include('48px')
      end

      it 'returns img tag when teammate has profile image' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
        allow(helper).to receive(:teammate_profile_image).with(goal.owner, size: 48).and_return('<img src="https://example.com/image.jpg" />'.html_safe)
        result = helper.goal_owner_image(goal, size: 48)
        
        expect(result).to include('img')
      end
    end

    context 'with Organization owner' do
      it 'returns div with organization initials' do
        goal = create(:goal, creator: creator_teammate, owner: company, privacy_level: 'everyone_in_company')
        result = helper.goal_owner_image(goal, size: 48)
        
        expect(result).to include('rounded-circle')
        expect(result).to include('bg-secondary')
        expect(result).to include('48px')
      end

      it 'uses the company logo when attached' do
        company.logo.attach(
          io: StringIO.new(File.binread(Rails.root.join('spec/fixtures/files/logo.png'))),
          filename: 'logo.png',
          content_type: 'image/png'
        )
        goal = create(:goal, creator: creator_teammate, owner: company, privacy_level: 'everyone_in_company')
        result = helper.goal_owner_image_content(goal, size: 48)

        expect(result).to include('img')
        expect(result).to include('rounded-circle')
        expect(result).not_to include('bg-secondary')
      end
    end

    context 'with Department owner' do
      it 'uses the department name only for initials, not parent hierarchy' do
        parent = create(:department, company: company, name: 'Engineering')
        department = create(:department, company: company, name: 'Platform Squad', parent_department: parent)
        goal = create(:goal, creator: creator_teammate, owner: department, company: company,
                      privacy_level: 'everyone_in_company')

        result = helper.goal_owner_image_content(goal, size: 48)

        expect(department.display_name).to include('>')
        expect(result).to include('PS')
        expect(result).not_to include('E>')
        expect(result).not_to include('EP')
      end

      it 'uses the department profile image when attached' do
        department = create(:department, company: company, name: 'Platform Squad')
        department.profile_image.attach(
          io: StringIO.new(File.binread(Rails.root.join('spec/fixtures/files/logo.png'))),
          filename: 'dept.png',
          content_type: 'image/png'
        )
        goal = create(:goal, creator: creator_teammate, owner: department, company: company,
                      privacy_level: 'everyone_in_company')

        result = helper.goal_owner_image_content(goal, size: 48)

        expect(result).to include('img')
        expect(result).not_to include('PS')
      end
    end

    context 'with Team owner' do
      it 'uses the team name for initials' do
        department = create(:department, company: company, name: 'Engineering')
        team = create(:team, company: company, department: department, name: 'Alpha Team')
        goal = create(:goal, creator: creator_teammate, owner: team, company: company,
                      privacy_level: 'everyone_in_company')

        result = helper.goal_owner_image_content(goal, size: 48)

        expect(result).to include('AT')
      end

      it 'uses the team profile image when attached' do
        team = create(:team, company: company, name: 'Alpha Team')
        team.profile_image.attach(
          io: StringIO.new(File.binread(Rails.root.join('spec/fixtures/files/logo.png'))),
          filename: 'team.png',
          content_type: 'image/png'
        )
        goal = create(:goal, creator: creator_teammate, owner: team, company: company,
                      privacy_level: 'everyone_in_company')

        result = helper.goal_owner_image_content(goal, size: 48)

        expect(result).to include('img')
        expect(result).not_to include('AT')
      end
    end

    context 'with nil owner' do
      it 'returns div with question mark' do
        goal = build(:goal, creator: creator_teammate, owner: nil)
        result = helper.goal_owner_image(goal, size: 48)
        
        expect(result).to include('?')
        expect(result).to include('rounded-circle')
      end
    end

    context 'with custom size' do
      it 'respects the size parameter' do
        goal = create(:goal, creator: creator_teammate, owner: creator_teammate)
        result = helper.goal_owner_image(goal, size: 64)
        
        expect(result).to include('64px')
      end
    end
  end

  describe '#organization_initials_circle' do
    it 'returns a div with initials' do
      result = helper.organization_initials_circle('AB', size: 48)
      
      expect(result).to include('AB')
      expect(result).to include('rounded-circle')
      expect(result).to include('bg-secondary')
      expect(result).to include('48px')
    end

    it 'handles single letter initials' do
      result = helper.organization_initials_circle('X', size: 32)
      
      expect(result).to include('X')
      expect(result).to include('32px')
    end
  end

  describe '#on_track_pill_options' do
    it 'returns nil for :na or blank' do
      expect(helper.on_track_pill_options(:na)).to be_nil
      expect(helper.on_track_pill_options(nil)).to be_nil
    end

    it 'returns dark green "On Track" for :good_green' do
      opts = helper.on_track_pill_options(:good_green)
      expect(opts[:label]).to eq('On Track')
      expect(opts[:style]).to include('#198754')
    end

    it 'returns light green "On Track" for :green' do
      opts = helper.on_track_pill_options(:green)
      expect(opts[:label]).to eq('On Track')
      expect(opts[:style]).to include('#a3cfbb')
    end

    it 'returns Stale for :stale' do
      opts = helper.on_track_pill_options(:stale)
      expect(opts[:label]).to eq('Stale')
      expect(opts[:class]).to include('bg-danger')
    end

    it 'returns yellow "Barely On-Track" for :yellow' do
      opts = helper.on_track_pill_options(:yellow)
      expect(opts[:label]).to eq('Barely On-Track')
      expect(opts[:class]).to include('bg-warning')
    end

    it 'returns red "Off Track" for :red' do
      opts = helper.on_track_pill_options(:red)
      expect(opts[:label]).to eq('Off Track')
      expect(opts[:class]).to include('bg-danger')
    end
  end

  describe '#nested_bulk_goals_example_text' do
    it 'appends the associated label in parentheses on every goal line' do
      text = helper.nested_bulk_goals_example_text('Quarterly Review')
      expect(text).to include('Objective 1 (Quarterly Review)')
      expect(text).to include('* Key Result 1 for Objective 1 (Quarterly Review)')
      expect(text).to include('    1. Activity 1 under KR 1 (Quarterly Review)')
      expect(text).to include('Objective 3 (Quarterly Review)')
    end

    it 'parses cleanly with Goals::ParseService' do
      text = helper.nested_bulk_goals_example_text('X')
      result = Goals::ParseService.new(text, 'quantitative_key_result').call
      expect(result[:errors]).to be_empty
      expect(result[:goals].length).to be >= 30
    end
  end

  describe '#goals_index_add_goals_button_initials_for' do
    it 'returns max_two_initials for CompanyTeammate_* owner param' do
      expect(helper.goals_index_add_goals_button_initials_for("CompanyTeammate_#{creator_teammate.id}"))
        .to eq(person.max_two_initials)
    end

    it 'returns nil for non-teammate owner params' do
      expect(helper.goals_index_add_goals_button_initials_for("Company_#{company.id}")).to be_nil
    end
  end

  describe 'status quick filter' do
    describe '#goal_status_quick_filter_selection' do
      it 'returns :all for blank or draft+active' do
        expect(helper.goal_status_quick_filter_selection({})).to eq(:all)
        expect(helper.goal_status_quick_filter_selection(status: [])).to eq(:all)
        expect(helper.goal_status_quick_filter_selection(status: %w[active draft])).to eq(:all)
      end

      it 'returns :draft and :active for single-status presets' do
        expect(helper.goal_status_quick_filter_selection(status: %w[draft])).to eq(:draft)
        expect(helper.goal_status_quick_filter_selection(status: %w[active])).to eq(:active)
      end

      it 'returns :custom when completed/archived or mixed sets are present' do
        expect(helper.goal_status_quick_filter_selection(status: %w[draft active completed])).to eq(:custom)
        expect(helper.goal_status_quick_filter_selection(status: %w[archived])).to eq(:custom)
      end
    end

    describe '#goal_status_quick_filter_path' do
      before do
        controller.params = ActionController::Parameters.new(
          controller: 'organizations/goals',
          action: 'index',
          organization_id: company.to_param,
          owner_id: 'my_relevant_goals',
          status: ['completed']
        )
      end

      it 'builds Only Active with status param and keeps owner filter' do
        path = helper.goal_status_quick_filter_path(company, :active)
        expect(path).to include('status')
        expect(path).to include('active')
        expect(path).to include('owner_id=my_relevant_goals')
        expect(path).not_to include('completed')
      end

      it 'clears status for Draft + Active' do
        path = helper.goal_status_quick_filter_path(company, :all)
        expect(path).not_to include('status')
        expect(path).to include('owner_id=my_relevant_goals')
      end

      it 'targets bulk edit when base is bulk_edit' do
        path = helper.goal_status_quick_filter_path(company, :draft, base: :bulk_edit)
        expect(path).to include('/goals/bulk_edit')
        expect(path).to include('status')
        expect(path).to include('draft')
      end
    end
  end
end

