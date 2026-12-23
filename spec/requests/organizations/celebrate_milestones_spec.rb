require 'rails_helper'

RSpec.describe 'Organizations::CelebrateMilestones', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let(:teammate) { CompanyTeammate.find(create(:teammate, person: person, organization: organization).id) }
  
  let(:ability1) { create(:ability, company: organization, name: 'Ruby Programming', created_by: person, updated_by: person) }
  let(:ability2) { create(:ability, company: organization, name: 'JavaScript', created_by: person, updated_by: person) }
  
  let(:person1) { create(:person, first_name: 'Alice', last_name: 'Smith') }
  let(:person2) { create(:person, first_name: 'Bob', last_name: 'Jones') }
  let(:person3) { create(:person, first_name: 'Charlie', last_name: 'Brown') }
  
  let(:teammate1) { CompanyTeammate.find(create(:teammate, person: person1, organization: organization).id) }
  let(:teammate2) { CompanyTeammate.find(create(:teammate, person: person2, organization: organization).id) }
  let(:teammate3) { CompanyTeammate.find(create(:teammate, person: person3, organization: organization).id) }
  
  let(:certifier_teammate) { CompanyTeammate.find(create(:teammate, person: create(:person), organization: organization).id) }
  
  before do
    allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(person)
    allow_any_instance_of(ApplicationController).to receive(:current_organization).and_return(organization)
    allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(teammate)
  end

  describe 'GET /organizations/:id/celebrate_milestones' do
    it 'renders successfully' do
      get celebrate_milestones_organization_path(organization)
      expect(response).to be_successful
    end

    it 'shows Bulk award milestones in the Other Milestone tools row' do
      get celebrate_milestones_organization_path(organization)
      expect(response.body).to include('Other Milestone tools:')
      expect(response.body).to include('Bulk award milestones')
    end

    it 'renders object lens switchers for Milestones · List' do
      allow_any_instance_of(OrganizationPolicy).to receive(:show?).and_return(true)
      allow_any_instance_of(OrganizationPolicy).to receive(:milestones_health?).and_return(true)
      allow_any_instance_of(OrganizationPolicy).to receive(:view_abilities?).and_return(true)

      get celebrate_milestones_organization_path(organization)
      expect(response).to be_successful
      expect(response.body).to include('Switch object')
      expect(response.body).to include('Switch page type')
      expect(response.body).to include(organization_milestones_health_path(organization))
      expect(response.body).to include(organization_insights_milestones_path(organization))
      expect(response.body).to include('Award a milestone')
      expect(response.body).to include(new_organization_teammate_milestone_path(organization))
      expect(response.body).not_to include('Add new Milestone')
    end

    it 'sets up all required instance variables' do
      # Create at least one published milestone for the test
      create(:teammate_milestone,
             teammate: teammate1,
             ability: ability1,
             milestone_level: 1,
             published_at: Time.current,
             published_by_teammate: certifier_teammate,
             certifying_teammate: certifier_teammate,
             attained_at: 10.days.ago)

      get celebrate_milestones_organization_path(organization)
      expect(assigns(:organization).id).to eq(organization.id)
      expect(assigns(:recent_milestones)).to be_present
      expect(assigns(:milestones_by_person)).to be_present
      expect(assigns(:current_filters)).to be_a(Hash)
      expect(assigns(:current_sort)).to be_present
      expect(assigns(:current_direction)).to be_present
      expect(assigns(:current_view)).to be_present
      expect(assigns(:current_spotlight)).to be_present
      expect(assigns(:current_attained)).to eq('all')
      expect(assigns(:current_timeframe)).to eq('last_90_days')
    end

    it 'shows the standard spotlight footer with my-milestones and timeframe chips' do
      get celebrate_milestones_organization_path(organization)
      expect(response).to be_successful
      expect(response.body).to include('Modify Filters')
      expect(response.body).to include('btn-group-xs')
      expect(response.body).to include('spotlight-footer-quick-filter')
      expect(response.body).to include('All milestones')
      expect(response.body).to include('My milestones')
      expect(response.body).to include('Last 30 days')
      expect(response.body).to include('Last 90 days')
      expect(response.body).to include('This year')
      expect(response.body).to include('All time')
      expect(response.body).to include('milestone-sort-direction')
      expect(response.body).to include('Sort:')
      expect(response.body).to include('spotlight-footer-popover')
    end

    it 'keeps the spotlight footer when spotlight is none' do
      get celebrate_milestones_organization_path(organization, spotlight: 'none')
      expect(response).to be_successful
      expect(assigns(:current_spotlight)).to eq('none')
      expect(response.body).to include('Modify Filters')
      expect(response.body).to include('All milestones')
      expect(response.body).to include('milestone-sort-direction')
    end

    it 'filters to my milestones' do
      mine = create(:teammate_milestone,
                    teammate: teammate,
                    ability: ability1,
                    milestone_level: 1,
                    published_at: Time.current,
                    published_by_teammate: certifier_teammate,
                    certifying_teammate: certifier_teammate,
                    attained_at: 4.days.ago)
      theirs = create(:teammate_milestone,
                      teammate: teammate1,
                      ability: ability1,
                      milestone_level: 2,
                      published_at: Time.current,
                      published_by_teammate: certifier_teammate,
                      certifying_teammate: certifier_teammate,
                      attained_at: 3.days.ago)

      get celebrate_milestones_organization_path(organization, attained: 'me')
      milestones = assigns(:recent_milestones)
      expect(milestones).to include(mine)
      expect(milestones).not_to include(theirs)
      expect(assigns(:current_attained)).to eq('me')
    end

    describe 'filtering by privacy' do
      let!(:published_milestone) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end
      
      let!(:private_milestone) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability1,
               milestone_level: 2,
               published_at: nil,
               certifying_teammate: certifier_teammate,
               attained_at: 5.days.ago)
      end

      it 'defaults to showing only published milestones' do
        get celebrate_milestones_organization_path(organization)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(published_milestone)
        expect(milestones).not_to include(private_milestone)
      end

      it 'filters to show only published when privacy=published' do
        get celebrate_milestones_organization_path(organization, privacy: 'published')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(published_milestone)
        expect(milestones).not_to include(private_milestone)
      end

      it 'hides private milestones the viewer may not see when privacy=private' do
        get celebrate_milestones_organization_path(organization, privacy: 'private')

        milestones = assigns(:recent_milestones)
        expect(milestones).not_to include(published_milestone)
        expect(milestones).not_to include(private_milestone)
        expect(response.body).to include('No Private Milestones You Can See')
      end

      it 'shows the viewer their own private milestones when privacy=private' do
        own_private = create(:teammate_milestone,
                             teammate: teammate,
                             ability: ability2,
                             milestone_level: 1,
                             published_at: nil,
                             certifying_teammate: certifier_teammate,
                             attained_at: 3.days.ago)

        get celebrate_milestones_organization_path(organization, privacy: 'private')

        milestones = assigns(:recent_milestones)
        expect(milestones).to include(own_private)
        expect(milestones).not_to include(private_milestone)
        expect(milestones).not_to include(published_milestone)
      end

      it 'shows private milestones the viewer certified when privacy=private' do
        certified = create(:teammate_milestone,
                           teammate: teammate3,
                           ability: ability2,
                           milestone_level: 1,
                           published_at: nil,
                           certifying_teammate: teammate,
                           attained_at: 3.days.ago)

        get celebrate_milestones_organization_path(organization, privacy: 'private')

        expect(assigns(:recent_milestones)).to contain_exactly(certified)
      end

      it 'shows every private milestone to people who manage employment' do
        allow_any_instance_of(CompanyTeammate).to receive(:can_manage_employment?).and_return(true)

        get celebrate_milestones_organization_path(organization, privacy: 'private')

        expect(assigns(:recent_milestones)).to include(private_milestone)
        expect(assigns(:recent_milestones)).not_to include(published_milestone)
      end

      it 'never shows milestones still waiting on a co-sign' do
        award = create(:milestone_award, :pending_cosign, teammate: teammate1, ability: ability2,
                                                          certifying_teammate: certifier_teammate)
        pending = create(:teammate_milestone,
                         teammate: teammate1,
                         ability: ability2,
                         milestone_level: 1,
                         published_at: Time.current,
                         published_by_teammate: certifier_teammate,
                         certifying_teammate: certifier_teammate,
                         milestone_award: award,
                         attained_at: 2.days.ago)

        get celebrate_milestones_organization_path(organization)

        expect(assigns(:recent_milestones)).to include(published_milestone)
        expect(assigns(:recent_milestones)).not_to include(pending)
      end
    end

    describe 'filtering by timeframe' do
      let!(:today_milestone) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: Date.current)
      end
      
      let!(:week_milestone) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability1,
               milestone_level: 2,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 3.days.ago)
      end
      
      let!(:old_milestone) do
        # Create a milestone that's definitely more than 90 days ago
        # Use 100 days ago to ensure it's outside the 90-day window
        create(:teammate_milestone,
               teammate: teammate3,
               ability: ability1,
               milestone_level: 3,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 100.days.ago.to_date)
      end
      
      let!(:old_milestone_this_year) do
        # Create a milestone from earlier in the current year for this_year test
        # Use beginning of year + 1 day if we're past that, otherwise use a date from earlier in the year
        past_date = if Date.current.beginning_of_year + 100.days <= Date.current
          Date.current.beginning_of_year + 1.day
        else
          # If we're early in the year, use a date from last year that will be in this_year filter
          # Actually, if we're this early, just use beginning_of_year
          Date.current.beginning_of_year
        end
        create(:teammate_milestone,
               teammate: teammate3,
               ability: ability2,
               milestone_level: 4,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: past_date)
      end

      it 'filters by today' do
        get celebrate_milestones_organization_path(organization, timeframe: 'today')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(today_milestone)
        expect(milestones).not_to include(week_milestone)
        expect(milestones).not_to include(old_milestone)
      end

      it 'filters by this_week' do
        get celebrate_milestones_organization_path(organization, timeframe: 'this_week')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(today_milestone)
        expect(milestones).to include(week_milestone)
        expect(milestones).not_to include(old_milestone)
      end

      it 'filters by last_30_days' do
        get celebrate_milestones_organization_path(organization, timeframe: 'last_30_days')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(today_milestone)
        expect(milestones).to include(week_milestone)
        expect(milestones).not_to include(old_milestone)
      end

      it 'filters by last_90_days' do
        get celebrate_milestones_organization_path(organization, timeframe: 'last_90_days')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(today_milestone)
        expect(milestones).to include(week_milestone)
        expect(milestones).not_to include(old_milestone)
      end

      it 'filters by this_year' do
        get celebrate_milestones_organization_path(organization, timeframe: 'this_year')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(today_milestone)
        expect(milestones).to include(week_milestone)
        expect(milestones).to include(old_milestone_this_year)
        # old_milestone might be from previous year, so don't check it
      end

      it 'shows all time when timeframe=all' do
        get celebrate_milestones_organization_path(organization, timeframe: 'all')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(today_milestone)
        expect(milestones).to include(week_milestone)
        expect(milestones).to include(old_milestone)
      end
    end

    describe 'filtering by ability' do
      let!(:milestone1) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end
      
      let!(:milestone2) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability2,
               milestone_level: 2,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 5.days.ago)
      end

      it 'filters by specific ability' do
        get celebrate_milestones_organization_path(organization, ability: ability1.id)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(milestone1)
        expect(milestones).not_to include(milestone2)
      end

      it 'shows all abilities when no filter' do
        get celebrate_milestones_organization_path(organization)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(milestone1)
        expect(milestones).to include(milestone2)
      end
    end

    describe 'filtering by milestone level' do
      let!(:level1_milestone) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end
      
      let!(:level3_milestone) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability1,
               milestone_level: 3,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 5.days.ago)
      end
      
      let!(:level5_milestone) do
        create(:teammate_milestone,
               teammate: teammate3,
               ability: ability1,
               milestone_level: 5,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 2.days.ago)
      end

      it 'filters by specific milestone level' do
        get celebrate_milestones_organization_path(organization, milestone_level: 3)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(level3_milestone)
        expect(milestones).not_to include(level1_milestone)
        expect(milestones).not_to include(level5_milestone)
      end

      it 'shows all levels when no filter' do
        get celebrate_milestones_organization_path(organization)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(level1_milestone)
        expect(milestones).to include(level3_milestone)
        expect(milestones).to include(level5_milestone)
      end
    end

    describe 'filtering by person' do
      let!(:person1_milestone) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end
      
      let!(:person2_milestone) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability1,
               milestone_level: 2,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 5.days.ago)
      end

      it 'filters by specific person' do
        get celebrate_milestones_organization_path(organization, person: person1.id)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(person1_milestone)
        expect(milestones).not_to include(person2_milestone)
      end

      it 'shows all people when no filter' do
        get celebrate_milestones_organization_path(organization)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(person1_milestone)
        expect(milestones).to include(person2_milestone)
      end
    end

    describe 'sorting' do
      let!(:old_milestone) do
        create(:teammate_milestone,
               teammate: teammate1, # Alice Smith
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end
      
      let!(:new_milestone) do
        create(:teammate_milestone,
               teammate: teammate2, # Bob Jones
               ability: ability1,
               milestone_level: 2,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 2.days.ago)
      end

      it 'defaults to sorting by attained_at descending' do
        get celebrate_milestones_organization_path(organization)
        
        milestones = assigns(:recent_milestones).to_a
        expect(milestones.first).to eq(new_milestone)
        expect(milestones.last).to eq(old_milestone)
      end

      it 'sorts by attained_at ascending' do
        get celebrate_milestones_organization_path(organization, sort: 'attained_at_asc')
        
        milestones = assigns(:recent_milestones).to_a
        expect(milestones.first).to eq(old_milestone)
        expect(milestones.last).to eq(new_milestone)
      end

      it 'sorts by person name ascending' do
        get celebrate_milestones_organization_path(organization, sort: 'person_name_asc')
        
        milestones = assigns(:recent_milestones).to_a
        # Jones comes before Smith alphabetically (ascending)
        alice_index = milestones.index { |m| m.teammate.person.last_name == 'Smith' }
        bob_index = milestones.index { |m| m.teammate.person.last_name == 'Jones' }
        expect(bob_index).to be < alice_index
      end

      it 'sorts by person name descending' do
        get celebrate_milestones_organization_path(organization, sort: 'person_name_desc')
        
        milestones = assigns(:recent_milestones).to_a
        # Smith comes before Jones (descending - reverse alphabetical)
        alice_index = milestones.index { |m| m.teammate.person.last_name == 'Smith' }
        bob_index = milestones.index { |m| m.teammate.person.last_name == 'Jones' }
        expect(alice_index).to be < bob_index
      end

      it 'sorts by ability name ascending' do
        milestone_js = create(:teammate_milestone,
                             teammate: teammate3,
                             ability: ability2,
                             milestone_level: 1,
                             published_at: Time.current,
                             published_by_teammate: certifier_teammate,
                             certifying_teammate: certifier_teammate,
                             attained_at: 1.day.ago)
        
        get celebrate_milestones_organization_path(organization, sort: 'ability_name_asc')
        
        milestones = assigns(:recent_milestones).to_a
        # JavaScript should come before Ruby Programming
        js_index = milestones.index(milestone_js)
        ruby_index = milestones.index { |m| m.ability == ability1 }
        expect(js_index).to be < ruby_index
      end

      it 'sorts by milestone level descending' do
        level5_milestone = create(:teammate_milestone,
                                  teammate: teammate3,
                                  ability: ability1,
                                  milestone_level: 5,
                                  published_at: Time.current,
                                  published_by_teammate: certifier_teammate,
                                  certifying_teammate: certifier_teammate,
                                  attained_at: 1.day.ago)
        
        get celebrate_milestones_organization_path(organization, sort: 'milestone_level_desc')
        
        milestones = assigns(:recent_milestones).to_a
        expect(milestones.first).to eq(level5_milestone)
      end

      it 'sorts by milestone level ascending' do
        level5_milestone = create(:teammate_milestone,
                                  teammate: teammate3,
                                  ability: ability1,
                                  milestone_level: 5,
                                  published_at: Time.current,
                                  published_by_teammate: certifier_teammate,
                                  certifying_teammate: certifier_teammate,
                                  attained_at: 1.day.ago)
        
        get celebrate_milestones_organization_path(organization, sort: 'milestone_level_asc')
        
        milestones = assigns(:recent_milestones).to_a
        expect(milestones.last).to eq(level5_milestone)
      end
    end

    describe 'view styles' do
      let!(:milestone) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end

      it 'defaults to the recipient-style wall of mini certificates' do
        milestone.teammate.person.update!(default_certificate_style: 'arcade')

        get celebrate_milestones_organization_path(organization)

        expect(assigns(:current_view)).to eq('wall_recipient')
        expect(response.body).to include('data-wall-style="wall_recipient"')
        expect(response.body).to include('milestone-certificate--mini')
        expect(response.body).to include('data-certificate-style="arcade"')
        expect(response.body).to include(certificate_organization_teammate_milestone_path(organization, milestone))
        expect(response.body).to include('Wall (Recipient&#39;s style)')
      end

      it 'uses the milestone style over the person default on the recipient wall' do
        milestone.teammate.person.update!(default_certificate_style: 'arcade')
        milestone.update!(certificate_style: 'diploma')

        get celebrate_milestones_organization_path(organization)

        expect(response.body).to include('data-certificate-style="diploma"')
        expect(response.body).not_to include('data-certificate-style="arcade"')
      end

      it 'shows a one-line meaning snippet on each mini certificate' do
        ability1.update!(milestone_1_description: 'Can explain **core concepts** to a new teammate.')

        get celebrate_milestones_organization_path(organization)

        expect(response.body).to include('milestone-certificate__snippet')
        expect(response.body).to include('Can explain core concepts to a new teammate.')
      end

      MilestoneCertificates::Context::STYLES.each do |style|
        it "renders the #{style.label} wall with every card in that style" do
          milestone.update!(certificate_style: (style.key == 'classic' ? 'sticker' : 'classic'))

          get celebrate_milestones_organization_path(organization, view: "wall_#{style.key}")

          expect(response).to be_successful
          expect(assigns(:current_view)).to eq("wall_#{style.key}")
          expect(response.body).to include(%(data-wall-style="#{style.key}"))
          expect(response.body).to include(%(data-certificate-style="#{style.key}"))
          expect(response.body).to include("Wall (#{style.label})")
        end
      end

      it 'maps the legacy wall view to the recipient-style wall' do
        get celebrate_milestones_organization_path(organization, view: 'wall')
        expect(assigns(:current_view)).to eq('wall_recipient')
      end

      it 'maps the retired Badge wall to the recipient-style wall' do
        get celebrate_milestones_organization_path(organization, view: 'wall_badge')
        expect(assigns(:current_view)).to eq('wall_recipient')
        expect(response.body).not_to include('data-certificate-style="badge"')
      end

      it 'maps the legacy cards view to the recipient-style wall' do
        get celebrate_milestones_organization_path(organization, view: 'cards')
        expect(assigns(:current_view)).to eq('wall_recipient')
      end

      %w[wall_trophy wall_confetti].each do |legacy|
        it "keeps the legacy #{legacy} view as the matching certificate-style wall" do
          get celebrate_milestones_organization_path(organization, view: legacy)
          expect(assigns(:current_view)).to eq(legacy)
          expect(response.body).to include(%(data-certificate-style="#{legacy.delete_prefix('wall_')}"))
        end
      end

      it 'falls back to the recipient-style wall for an unknown view' do
        get celebrate_milestones_organization_path(organization, view: 'nonsense')
        expect(assigns(:current_view)).to eq('wall_recipient')
      end

      it 'sets table view with a certificate link' do
        get celebrate_milestones_organization_path(organization, view: 'table')
        expect(assigns(:current_view)).to eq('table')
        expect(response.body).to include('View certificate')
        expect(response.body).to include(certificate_organization_teammate_milestone_path(organization, milestone))
        expect(response.body).not_to include('milestone-certificate--mini')
      end

      it 'sets list view with a certificate link' do
        get celebrate_milestones_organization_path(organization, view: 'list')
        expect(assigns(:current_view)).to eq('list')
        expect(response.body).to include('View certificate')
        expect(response.body).not_to include('milestone-certificate--mini')
      end

      it 'supports viewStyle parameter' do
        get celebrate_milestones_organization_path(organization, viewStyle: 'wall_diploma')
        expect(assigns(:current_view)).to eq('wall_diploma')
      end

      it 'prefers view over viewStyle' do
        get celebrate_milestones_organization_path(organization, view: 'wall_trophy', viewStyle: 'wall_diploma')
        expect(assigns(:current_view)).to eq('wall_trophy')
      end

      it "shows each recipient's profile photo on the photo wall" do
        create(:teammate_identity, :slack, teammate: teammate1, profile_image_url: 'https://example.com/alice-slack.jpg')

        get celebrate_milestones_organization_path(organization, view: 'wall_photo')

        expect(response).to be_successful
        expect(response.body).to include('https://example.com/alice-slack.jpg')
      end

      it 'keeps the wall query count flat as milestones grow' do
        add_milestones = lambda do
          [teammate2, teammate3].each do |recipient|
            create(:teammate_identity, :slack, teammate: recipient, profile_image_url: "https://example.com/#{recipient.id}.jpg")
            create(:teammate_milestone,
                   teammate: recipient,
                   ability: ability2,
                   milestone_level: 2,
                   published_at: Time.current,
                   published_by_teammate: certifier_teammate,
                   certifying_teammate: certifier_teammate,
                   attained_at: 5.days.ago)
          end
        end

        expect_flat_query_count(grow: add_milestones) do
          get celebrate_milestones_organization_path(organization, view: 'wall_photo')
        end
      end
    end

    describe 'spotlights' do
      let!(:recent_milestone) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 1.day.ago)
      end
      
      let!(:level5_milestone) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability1,
               milestone_level: 5,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
      end
      
      let!(:old_milestone) do
        create(:teammate_milestone,
               teammate: teammate3,
               ability: ability2,
               milestone_level: 3,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 50.days.ago)
      end

      it 'defaults to overview spotlight' do
        get celebrate_milestones_organization_path(organization)
        expect(assigns(:current_spotlight)).to eq('overview')
      end

      it 'sets overview spotlight' do
        get celebrate_milestones_organization_path(organization, spotlight: 'overview')
        expect(assigns(:current_spotlight)).to eq('overview')
        expect(response.body).to include('Milestone Overview')
        expect(response.body).to include('Total Milestones')
        expect(response.body).to include('People Celebrated')
        expect(response.body).to include('Recent (30 days)')
        expect(response.body).not_to include('Level 5 Achievements')
      end

      it 'shows this quarter\'s Level Ups' do
        travel_to(Date.current.beginning_of_quarter + 20.days) do
          create(:teammate_milestone,
                 teammate: teammate3,
                 ability: ability2,
                 milestone_level: 2,
                 published_at: Time.current,
                 published_by_teammate: certifier_teammate,
                 certifying_teammate: certifier_teammate,
                 attained_at: 2.days.ago)

          get celebrate_milestones_organization_path(organization, spotlight: 'quarter_level_ups')

          expect(assigns(:current_spotlight)).to eq('quarter_level_ups')
          expect(response.body).to include('spotlight-quarter-level-ups')
          expect(response.body).to include('This quarter&#39;s Level Ups')
          expect(response.body).to include('Charlie Brown')
          expect(response.body).to include('leveled up to')
        end
      end

      it 'shows the Level 4 & 5 Hall of Fame across all time' do
        create(:teammate_milestone,
               teammate: teammate3,
               ability: ability1,
               milestone_level: 4,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 2.years.ago)

        get celebrate_milestones_organization_path(organization, spotlight: 'hall_of_fame')

        expect(assigns(:current_spotlight)).to eq('hall_of_fame')
        expect(response.body).to include('spotlight-hall-of-fame')
        expect(response.body).to include('Level 4 &amp; 5 Hall of Fame')
        expect(response.body).to include('Bob Jones')
        expect(response.body).to include('Charlie Brown')
        expect(response.body).to include('★★★★★')
      end

      it 'shows abilities in motion with goal and award counts' do
        goal = create(:goal, owner: teammate1, creator: teammate1, title: 'Learn more Ruby')
        GoalAssociation.create!(goal: goal, associable: ability1)

        get celebrate_milestones_organization_path(organization, spotlight: 'abilities_in_motion')

        expect(assigns(:current_spotlight)).to eq('abilities_in_motion')
        expect(response.body).to include('spotlight-abilities-in-motion')
        expect(response.body).to include('Teammates with open goals')
        expect(response.body).to include('Ruby Programming')
        expect(response.body).to include(organization_ability_path(organization, ability1))
      end

      it 'shows top awarders and co-signers' do
        get celebrate_milestones_organization_path(organization, spotlight: 'top_awarders')

        expect(assigns(:current_spotlight)).to eq('top_awarders')
        expect(response.body).to include('spotlight-top-awarders')
        expect(response.body).to include('Top awarders')
        expect(response.body).to include('Top co-signers')
        expect(response.body).to include(certifier_teammate.person.display_name)
        expect(response.body).to include('3 awards')
        expect(response.body).to include('No co-signs in this timeframe yet.')
      end

      %w[high_achievers level_5 recent].each do |retired|
        it "falls back to the overview for the retired #{retired} spotlight" do
          get celebrate_milestones_organization_path(organization, spotlight: retired)
          expect(assigns(:current_spotlight)).to eq('overview')
          expect(response.body).to include('Milestone Overview')
        end
      end
    end

    describe 'combined filters' do
      let!(:milestone1) do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 3,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 5.days.ago)
      end
      
      let!(:milestone2) do
        create(:teammate_milestone,
               teammate: teammate2,
               ability: ability2,
               milestone_level: 5,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 2.days.ago)
      end

      it 'combines multiple filters' do
        get celebrate_milestones_organization_path(organization,
                                                   ability: ability1.id,
                                                   milestone_level: 3,
                                                   timeframe: 'last_30_days')
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(milestone1)
        expect(milestones).not_to include(milestone2)
      end

      it 'combines filters with sorting' do
        get celebrate_milestones_organization_path(organization,
                                                   ability: ability1.id,
                                                   sort: 'attained_at_asc')
        
        milestones = assigns(:recent_milestones).to_a
        expect(milestones).to include(milestone1)
        expect(milestones).not_to include(milestone2)
      end

      it 'combines filters with view style' do
        get celebrate_milestones_organization_path(organization,
                                                   ability: ability1.id,
                                                   view: 'wall_minimal')
        
        expect(assigns(:current_view)).to eq('wall_minimal')
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(milestone1)
      end

      it 'combines filters with spotlight' do
        get celebrate_milestones_organization_path(organization,
                                                   ability: ability1.id,
                                                   spotlight: 'overview')
        
        expect(assigns(:current_spotlight)).to eq('overview')
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(milestone1)
      end
    end

    describe 'current_filters tracking' do
      it 'tracks privacy filter' do
        get celebrate_milestones_organization_path(organization, privacy: 'published')
        expect(assigns(:current_filters)[:privacy]).to eq('published')
      end

      it 'tracks timeframe filter' do
        get celebrate_milestones_organization_path(organization, timeframe: 'last_30_days')
        expect(assigns(:current_filters)[:timeframe]).to eq('last_30_days')
      end

      it 'tracks ability filter' do
        get celebrate_milestones_organization_path(organization, ability: ability1.id)
        expect(assigns(:current_filters)[:ability]).to eq(ability1.id.to_s)
      end

      it 'tracks milestone_level filter' do
        get celebrate_milestones_organization_path(organization, milestone_level: 3)
        expect(assigns(:current_filters)[:milestone_level]).to eq('3')
      end

      it 'tracks person filter' do
        get celebrate_milestones_organization_path(organization, person: person1.id)
        expect(assigns(:current_filters)[:person]).to eq(person1.id.to_s)
      end
    end

    describe 'empty states' do
      it 'handles no milestones gracefully' do
        get celebrate_milestones_organization_path(organization)
        
        expect(response).to be_successful
        expect(assigns(:recent_milestones)).to be_empty
        expect(response.body).to include('No Published Milestones')
      end

      it 'handles no milestones matching filters' do
        create(:teammate_milestone,
               teammate: teammate1,
               ability: ability1,
               milestone_level: 1,
               published_at: Time.current,
               published_by_teammate: certifier_teammate,
               certifying_teammate: certifier_teammate,
               attained_at: 10.days.ago)
        
        get celebrate_milestones_organization_path(organization, ability: ability2.id)
        
        expect(response).to be_successful
        expect(assigns(:recent_milestones)).to be_empty
      end
    end

    describe 'authorization' do
      let(:other_organization) { create(:organization) }
      let(:other_person) { create(:person) }
      let(:other_teammate) { CompanyTeammate.find(create(:teammate, person: other_person, organization: other_organization).id) }

      before do
        allow_any_instance_of(ApplicationController).to receive(:current_person).and_return(other_person)
        allow_any_instance_of(ApplicationController).to receive(:current_organization).and_return(other_organization)
        allow_any_instance_of(ApplicationController).to receive(:current_company_teammate).and_return(other_teammate)
      end

      it 'only shows milestones from the current organization' do
        milestone_other_org = create(:teammate_milestone,
                                     teammate: other_teammate,
                                     ability: create(:ability, company: other_organization),
                                     milestone_level: 1,
                                     published_at: Time.current,
                                     published_by_teammate: certifier_teammate,
                                     certifying_teammate: certifier_teammate,
                                     attained_at: 10.days.ago)
        
        milestone_this_org = create(:teammate_milestone,
                                    teammate: teammate1,
                                    ability: ability1,
                                    milestone_level: 1,
                                    published_at: Time.current,
                                    published_by_teammate: certifier_teammate,
                                    certifying_teammate: certifier_teammate,
                                    attained_at: 10.days.ago)
        
        get celebrate_milestones_organization_path(other_organization)
        
        milestones = assigns(:recent_milestones)
        expect(milestones).to include(milestone_other_org)
        expect(milestones).not_to include(milestone_this_org)
      end
    end
  end

  describe 'GET /organizations/:organization_id/teammate_milestones/customize_view' do
    before do
      # Ensure abilities and people are created before tests
      ability1
      ability2
      teammate1
      teammate2
      teammate3
    end

    it 'renders successfully' do
      get customize_view_organization_teammate_milestones_path(organization)
      expect(response).to have_http_status(:success)
    end

    it 'renders the customize view template with overlay layout' do
      get customize_view_organization_teammate_milestones_path(organization)
      expect(response).to render_template(:customize_view)
      expect(response).to render_template(layout: 'overlay')
    end

    it 'displays the customize view title' do
      get customize_view_organization_teammate_milestones_path(organization)
      expect(response.body).to include('Customize Milestones View')
    end

    it 'loads current filters and view state from params' do
      get customize_view_organization_teammate_milestones_path(organization,
                                                                ability: ability1.id,
                                                                milestone_level: 3,
                                                                timeframe: 'last_30_days',
                                                                privacy: 'published',
                                                                person: person1.id,
                                                                sort: 'attained_at',
                                                                direction: 'asc',
                                                                view: 'wall_minimal',
                                                                spotlight: 'hall_of_fame')

      expect(response).to have_http_status(:success)
      expect(response.body).to match(/id="view_wall_minimal"[^>]*checked/)
      expect(response.body).to match(/id="spotlight_hall_of_fame"[^>]*checked/)
      expect(response.body).to include('attained_at')
      expect(assigns(:current_sort)).to eq('attained_at')
      expect(assigns(:current_direction)).to eq('asc')
    end

    it 'sets return URL with current params' do
      get customize_view_organization_teammate_milestones_path(organization,
                                                                view: 'wall_trophy',
                                                                sort: 'attained_at_desc')
      
      expect(response).to have_http_status(:success)
      expect(response.body).to include(celebrate_milestones_organization_path(organization))
    end

    it 'displays all view style options' do
      get customize_view_organization_teammate_milestones_path(organization)
      
      expect(response.body).to include('Table')
      expect(response.body).to include('List')
      expect(response.body).to include('Wall (Recipient&#39;s style)')
      MilestoneCertificates::Context::STYLES.each do |style|
        expect(response.body).to include("Wall (#{style.label})")
        expect(response.body).to include(%(id="view_wall_#{style.key}"))
      end
      expect(response.body).not_to include('Wall (Badge)')
      style_positions = %w[classic photo minimal confetti sticker arcade trophy diploma].map { |key| response.body.index(%(id="view_wall_#{key}")) }
      expect(style_positions).to eq(style_positions.sort)
    end

    it 'displays all filter options' do
      get customize_view_organization_teammate_milestones_path(organization)

      expect(response.body).to include('Whose milestones')
      expect(response.body).to include('All milestones')
      expect(response.body).to include('My milestones')
      expect(response.body).to include('Timeframe')
      expect(response.body).to include('Ability')
      expect(response.body).to include('Milestone Level')
      expect(response.body).to include('Person')
      expect(response.body).to include('Privacy')
    end

    it 'displays all sort options' do
      get customize_view_organization_teammate_milestones_path(organization)

      expect(response.body).to include('Attained date')
      expect(response.body).to include('Person name')
      expect(response.body).to include('Ability name')
      expect(response.body).to include('Milestone level')
      expect(response.body).to include('Ascending')
      expect(response.body).to include('Descending')
    end

    it 'displays all spotlight options' do
      get customize_view_organization_teammate_milestones_path(organization)
      
      expect(response.body).to include('Milestone Overview')
      expect(response.body).to include('This quarter&#39;s Level Ups')
      expect(response.body).to include('Level 4 &amp; 5 Hall of Fame')
      expect(response.body).to include('Abilities in motion')
      expect(response.body).to include('Top awarders &amp; co-signers')
      expect(response.body).to include('No Spotlight')
      expect(response.body).not_to include('High Achievers')
    end

    it 'shows available abilities in the filter dropdown' do
      # Ensure abilities are created and associated with the organization
      ability1 # trigger creation
      ability2 # trigger creation
      
      get customize_view_organization_teammate_milestones_path(organization)
      
      # The abilities should be in the select dropdown
      expect(response.body).to include(ability1.name)
      expect(response.body).to include(ability2.name)
    end

    it 'shows available people in the filter dropdown' do
      # Ensure people have teammates in the organization
      teammate1 # trigger creation
      teammate2 # trigger creation
      teammate3 # trigger creation
      
      get customize_view_organization_teammate_milestones_path(organization)
      
      # The people should be in the select dropdown (only active teammates)
      expect(response.body).to include(person1.display_name)
      expect(response.body).to include(person2.display_name)
      expect(response.body).to include(person3.display_name)
    end

    it 'preserves current view state when loading' do
      get customize_view_organization_teammate_milestones_path(organization,
                                                                view: 'wall_confetti',
                                                                sort: 'milestone_level_desc',
                                                                spotlight: 'top_awarders')

      expect(response.body).to match(/id="view_wall_confetti"[^>]*checked/)
      expect(response.body).to match(/id="spotlight_top_awarders"[^>]*checked/)
      expect(assigns(:current_sort)).to eq('milestone_level')
      expect(assigns(:current_direction)).to eq('desc')
    end

    it 'defaults to the recipient-style wall when no view specified' do
      get customize_view_organization_teammate_milestones_path(organization)

      expect(response.body).to match(/id="view_wall_recipient"[^>]*checked/)
    end

    it 'explains the private filter stays inside privacy boundaries' do
      get customize_view_organization_teammate_milestones_path(organization)

      expect(response.body).to include('Private shows only the unpublished milestones you can already see.')
    end

    it 'defaults to overview spotlight when no spotlight specified' do
      get customize_view_organization_teammate_milestones_path(organization)
      
      # Check that overview is selected by default
      expect(response.body).to match(/id="spotlight_overview"[^>]*checked/)
    end
  end

  describe 'PATCH /organizations/:organization_id/teammate_milestones/update_view' do
    it 'redirects to celebrate_milestones with view params' do
      patch update_view_organization_teammate_milestones_path(organization),
            params: {
              view: 'wall_minimal',
              sort: 'attained_at_desc',
              spotlight: 'hall_of_fame'
            }
      
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include(celebrate_milestones_organization_path(organization))
      expect(response.location).to include('view=wall_minimal')
      expect(response.location).to include('sort=attained_at_desc')
      expect(response.location).to include('spotlight=hall_of_fame')
    end

    it 'redirects with filter params' do
      patch update_view_organization_teammate_milestones_path(organization),
            params: {
              ability: ability1.id,
              milestone_level: 3,
              timeframe: 'last_30_days',
              privacy: 'published'
            }
      
      expect(response).to have_http_status(:redirect)
      expect(response.location).to include("ability=#{ability1.id}")
      expect(response.location).to include('milestone_level=3')
      expect(response.location).to include('timeframe=last_30_days')
      expect(response.location).to include('privacy=published')
    end

    it 'shows success notice' do
      patch update_view_organization_teammate_milestones_path(organization),
            params: { view: 'wall_trophy' }
      
      expect(flash[:notice]).to eq('View updated successfully.')
    end

    it 'preserves all params when redirecting' do
      patch update_view_organization_teammate_milestones_path(organization),
            params: {
              view: 'table',
              sort: 'person_name_asc',
              spotlight: 'quarter_level_ups',
              ability: ability1.id,
              milestone_level: 2,
              timeframe: 'this_week',
              privacy: 'private',
              person: person1.id
            }
      
      expect(response).to have_http_status(:redirect)
      location = response.location
      expect(location).to include('view=table')
      expect(location).to include('sort=person_name_asc')
      expect(location).to include('spotlight=quarter_level_ups')
      expect(location).to include("ability=#{ability1.id}")
      expect(location).to include('milestone_level=2')
      expect(location).to include('timeframe=this_week')
      expect(location).to include('privacy=private')
      expect(location).to include("person=#{person1.id}")
    end
  end
end

