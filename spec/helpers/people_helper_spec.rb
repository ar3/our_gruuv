require 'rails_helper'

RSpec.describe PeopleHelper, type: :helper do
  describe '#people_current_view_name' do
    # Test the helper method by stubbing the controller/action context
    # Since helper specs have controller context, we need to stub properly
    
    context 'when action is show' do
      before do
        allow(helper).to receive(:action_name).and_return('show')
      end
      
      it 'returns Profile Settings for people controller' do
        allow(helper).to receive(:controller_name).and_return('people')
        expect(helper.people_current_view_name).to eq('Profile Settings')
      end
      
      it 'returns Clarity Check-ins for check_ins controller' do
        allow(helper).to receive(:controller_name).and_return('check_ins')
        expect(helper.people_current_view_name).to eq('Clarity Check-ins')
      end
      
      it 'returns Clarity Check-ins for finalizations controller' do
        allow(helper).to receive(:controller_name).and_return('finalizations')
        expect(helper.people_current_view_name).to eq('Clarity Check-ins')
      end
      
      it 'returns Seat Management for position controller' do
        allow(helper).to receive(:controller_name).and_return('position')
        expect(helper.people_current_view_name).to eq('Seat Management')
      end
    end

    it 'returns Set Assignments for assignment_tenure_check_in_bypass action' do
      allow(helper).to receive(:action_name).and_return('assignment_tenure_check_in_bypass')
      allow(helper).to receive(:controller_name).and_return('company_teammates')
      expect(helper.people_current_view_name).to eq('Set Assignments')
    end

    it 'returns Clarity Check-ins for check_ins review_most_recent action' do
      allow(helper).to receive(:action_name).and_return('review_most_recent')
      allow(helper).to receive(:controller_name).and_return('check_ins')
      expect(helper.people_current_view_name).to eq('Clarity Check-ins')
    end

    it 'returns Clarity Check-ins for check_ins hub action' do
      allow(helper).to receive(:action_name).and_return('hub')
      allow(helper).to receive(:controller_name).and_return('check_ins')
      expect(helper.people_current_view_name).to eq('Clarity Check-ins')
    end

    it 'returns Clarity Check-ins for check_ins up_next action' do
      allow(helper).to receive(:action_name).and_return('up_next')
      allow(helper).to receive(:controller_name).and_return('check_ins')
      expect(helper.people_current_view_name).to eq('Clarity Check-ins')
    end

    it 'reports clarity check-ins view active for up_next' do
      allow(helper).to receive(:action_name).and_return('up_next')
      allow(helper).to receive(:controller_name).and_return('check_ins')
      expect(helper.clarity_check_ins_view_active?).to eq(true)
    end

    it 'returns 1-by-1 clarity check-in for single-item assignment pages' do
      allow(helper).to receive(:action_name).and_return('show')
      allow(helper).to receive(:controller_name).and_return('assignments')
      allow(helper).to receive(:controller_path).and_return('organizations/teammates/assignments')
      expect(helper.people_current_view_name).to eq('1-by-1 clarity check-in')
      expect(helper.clarity_check_ins_view_active?).to eq(true)
    end

    it 'returns My One Clarity Action for one_on_one_links show action' do
      allow(helper).to receive(:action_name).and_return('show')
      allow(helper).to receive(:controller_name).and_return('one_on_one_links')
      expect(helper.people_current_view_name).to eq('My One Clarity Action')
    end

    it 'returns Consult OG for maap_teammate_growth show action' do
      allow(helper).to receive(:action_name).and_return('show')
      allow(helper).to receive(:controller_name).and_return('maap_teammate_growth')
      allow(helper).to receive(:controller_path).and_return('organizations/company_teammates/maap_teammate_growth')
      expect(helper.people_current_view_name).to eq('Consult OG')
    end

    it 'returns Public Profile for public action' do
      allow(helper).to receive(:action_name).and_return('public')
      allow(helper).to receive(:controller_name).and_return('people')
      helper.instance_variable_set(:@teammate, nil)
      expect(helper.people_current_view_name).to eq('Public Profile')
    end

    it 'returns possessive True JD teammate view for teammate action' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('teammate')
      allow(helper).to receive(:controller_name).and_return('people')
      allow(helper).to receive(:instance_variable_get).with(:@teammate).and_return(teammate)
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's True JD (teammate)")
    end

    it 'returns possessive True JD manager view for complete_picture action' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('complete_picture')
      allow(helper).to receive(:controller_name).and_return('people')
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's True JD (manager)")
    end

    it 'returns possessive True JD print/sign view for true_jd_print action' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('true_jd_print')
      allow(helper).to receive(:controller_name).and_return('company_teammates')
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's True JD (print/sign)")
    end

    it 'returns possessive True JD print/sign view for job_description_acknowledgements' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('index')
      allow(helper).to receive(:controller_name).and_return('job_description_acknowledgements')
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's True JD (print/sign)")
    end

    it 'returns possessive True JD print/sign view for a specific signed JD show page' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('show')
      allow(helper).to receive(:controller_name).and_return('job_description_acknowledgements')
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's True JD (print/sign)")
    end

    it 'returns possessive Growth for my_growth_experiences on company_teammates' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('my_growth_experiences')
      allow(helper).to receive(:controller_name).and_return('company_teammates')
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's Growth")
    end

    it 'returns possessive Growth for my_growth_whole_person on company_teammates' do
      teammate = instance_double(CompanyTeammate, person: instance_double(Person, casual_name: 'Alex'))
      allow(helper).to receive(:action_name).and_return('my_growth_whole_person')
      allow(helper).to receive(:controller_name).and_return('company_teammates')
      helper.instance_variable_set(:@teammate, teammate)
      expect(helper.people_current_view_name).to eq("Alex's Growth")
    end

    it 'returns Clarity Check-ins for audit action' do
      allow(helper).to receive(:action_name).and_return('audit')
      allow(helper).to receive(:controller_name).and_return('employees')
      expect(helper.people_current_view_name).to eq('Clarity Check-ins')
    end

    it 'returns Kudos Points for kudos_points action' do
      allow(helper).to receive(:action_name).and_return('kudos_points')
      allow(helper).to receive(:controller_name).and_return('company_teammates')
      allow(helper).to receive(:company_label_plural).with('kudos_point', 'Kudos Point').and_return('Kudos Points')
      expect(helper.people_current_view_name).to eq('Kudos Points')
    end

    it 'returns custom kudos label for kudos_points when company has kudos_point preference' do
      allow(helper).to receive(:action_name).and_return('kudos_points')
      allow(helper).to receive(:controller_name).and_return('company_teammates')
      allow(helper).to receive(:company_label_plural).with('kudos_point', 'Kudos Point').and_return('Stars')
      expect(helper.people_current_view_name).to eq('Stars')
    end

    it 'returns Check-In for check_in action' do
      allow(helper).to receive(:action_name).and_return('check_in')
      allow(helper).to receive(:controller_name).and_return('people')
      expect(helper.people_current_view_name).to eq('Check-In')
    end

    it 'returns Profile Settings when action_name is nil' do
      allow(helper).to receive(:action_name).and_return(nil)
      allow(helper).to receive(:controller_name).and_return('people')
      expect(helper.people_current_view_name).to eq('Profile Settings')
    end
  end

  describe '#slack_connection_status' do
    let(:person) { create(:person) }
    let(:organization) { create(:organization, :company) }
    let(:teammate) { create(:teammate, person: person, organization: organization) }

    context 'when person has Slack identity for organization' do
      let!(:slack_identity) { create(:teammate_identity, :slack, teammate: teammate) }

      it 'returns connected status with organization name' do
        result = helper.slack_connection_status(person, organization)
        expect(result).to include('Connected to')
        expect(result).to include(organization.name)
        expect(result).to include('check-circle')
        expect(result).to include('text-success')
      end
    end

    context 'when person has no Slack identity for organization' do
      it 'returns not connected status' do
        result = helper.slack_connection_status(person, organization)
        expect(result).to include('Not connected to')
        expect(result).to include(organization.name)
        expect(result).to include('text-muted')
      end
    end
  end

  describe '#identity_provider_icon' do
    let(:person) { create(:person) }
    let(:organization) { create(:organization, :company) }
    let(:teammate) { create(:teammate, person: person, organization: organization) }

    it 'returns bi-google for google_oauth2 provider' do
      identity = create(:person_identity, :google, person: person)
      expect(helper.identity_provider_icon(identity)).to eq('bi-google')
    end

    it 'returns bi-envelope for email provider' do
      identity = create(:person_identity, :email, person: person)
      expect(helper.identity_provider_icon(identity)).to eq('bi-envelope')
    end

    it 'returns bi-slack for slack provider' do
      identity = create(:teammate_identity, :slack, teammate: teammate)
      expect(helper.identity_provider_icon(identity)).to eq('bi-slack')
    end

    it 'returns bi-slack for slack_search provider' do
      identity = create(:teammate_identity, :slack_search, teammate: teammate)
      expect(helper.identity_provider_icon(identity)).to eq('bi-slack')
    end

    it 'returns bi-kanban for asana provider' do
      identity = create(:teammate_identity, :asana, teammate: teammate)
      expect(helper.identity_provider_icon(identity)).to eq('bi-kanban')
    end
  end

  describe '#identity_provider_name' do
    let(:person) { create(:person) }
    let(:organization) { create(:organization, :company) }
    let(:teammate) { create(:teammate, person: person, organization: organization) }

    it 'returns Google for google_oauth2 provider' do
      identity = create(:person_identity, :google, person: person)
      expect(helper.identity_provider_name(identity)).to eq('Google')
    end

    it 'returns Email for email provider' do
      identity = create(:person_identity, :email, person: person)
      expect(helper.identity_provider_name(identity)).to eq('Email')
    end

    it 'returns Slack for slack provider' do
      identity = create(:teammate_identity, :slack, teammate: teammate)
      expect(helper.identity_provider_name(identity)).to eq('Slack')
    end

    it 'returns Slack (search) for slack_search provider' do
      identity = create(:teammate_identity, :slack_search, teammate: teammate)
      expect(helper.identity_provider_name(identity)).to eq('Slack (search)')
    end

    it 'returns Asana for asana provider' do
      identity = create(:teammate_identity, :asana, teammate: teammate)
      expect(helper.identity_provider_name(identity)).to eq('Asana')
    end
  end

  describe '#identity_status_badge' do
    let(:person) { create(:person) }
    let(:organization) { create(:organization, :company, name: 'Test Company') }
    let(:teammate) { create(:teammate, person: person, organization: organization) }

    context 'for PersonIdentity' do
      it 'returns Connected badge for Google identity' do
        identity = create(:person_identity, :google, person: person)
        result = helper.identity_status_badge(identity)
        expect(result).to include('Connected')
        expect(result).to include('badge bg-success')
      end

      it 'returns Email badge for email identity' do
        identity = create(:person_identity, :email, person: person)
        result = helper.identity_status_badge(identity)
        expect(result).to include('Email')
        expect(result).to include('badge bg-secondary')
      end
    end

    context 'for TeammateIdentity' do
      it 'returns organization name badge for Slack identity' do
        identity = create(:teammate_identity, :slack, teammate: teammate)
        result = helper.identity_status_badge(identity)
        expect(result).to include(organization.display_name)
        expect(result).to include('badge bg-info')
      end

      it 'returns organization name badge for Asana identity' do
        identity = create(:teammate_identity, :asana, teammate: teammate)
        result = helper.identity_status_badge(identity)
        expect(result).to include(organization.display_name)
        expect(result).to include('badge bg-info')
      end
    end
  end

  describe '#disconnect_identity_button' do
    let(:person) { create(:person) }
    let(:organization) { create(:organization, :company) }
    let(:teammate) { create(:teammate, person: person, organization: organization) }

    before do
      # Stub the helper methods that are called
      allow(helper).to receive(:can_disconnect_identity?).and_return(true)
      allow(helper).to receive(:disconnect_identity_path).and_return('/profile/identities/1')
    end

    it 'returns button for PersonIdentity' do
      identity = create(:person_identity, :google, person: person)
      result = helper.disconnect_identity_button(identity)
      expect(result).to be_present
      expect(result).to include('Disconnect')
    end

    it 'returns nil for TeammateIdentity' do
      identity = create(:teammate_identity, :slack, teammate: teammate)
      result = helper.disconnect_identity_button(identity)
      expect(result).to be_nil
    end
  end

  describe '#identity_raw_data_button' do
    let(:person) { create(:person) }
    let(:organization) { create(:organization, :company) }
    let(:teammate) { create(:teammate, person: person, organization: organization) }

    it 'returns details element for identity with raw_data' do
      identity = create(:person_identity, :google, person: person, raw_data: { 'test' => 'data' })
      result = helper.identity_raw_data_button(identity)
      expect(result).to be_present
      expect(result).to include('View Raw Data')
    end

    it 'returns nil for identity without raw_data' do
      identity = create(:person_identity, :google, person: person, raw_data: nil)
      result = helper.identity_raw_data_button(identity)
      expect(result).to be_nil
    end

    it 'works for TeammateIdentity' do
      identity = create(:teammate_identity, :slack, teammate: teammate, raw_data: { 'test' => 'data' })
      result = helper.identity_raw_data_button(identity)
      expect(result).to be_present
      expect(result).to include('View Raw Data')
    end
  end
end
