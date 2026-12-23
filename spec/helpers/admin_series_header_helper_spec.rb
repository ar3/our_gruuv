require 'rails_helper'

RSpec.describe AdminSeriesHeaderHelper, type: :helper do
  let(:organization) { create(:organization) }

  before do
    without_partial_double_verification do
      allow(helper).to receive(:policy).and_return(double(view_company_preferences?: true, view_prompt_templates?: false, view_slack_settings?: true, show?: true, view_bulk_sync_events?: false, view_billing?: false))
      allow(helper).to receive(:company_label_plural).and_return('Prompts')
    end
  end

  describe '#admin_series_members' do
    it 'starts with Directory and includes only permitted admin pages' do
      keys = helper.admin_series_members(organization).map { |member| member[:key] }

      expect(keys.first).to eq(:directory)
      expect(keys).to include(:company_preferences, :slack, :integrations, :value)
      expect(keys).not_to include(:prompt_templates, :bulk_sync_events, :bulk_downloads, :billing)
    end
  end

  describe '#admin_series_current_key' do
    it 'maps admin controllers to their member key' do
      allow(helper).to receive(:controller_path).and_return('organizations/integrations')
      allow(helper).to receive(:action_name).and_return('show')

      expect(helper.admin_series_current_key).to eq(:integrations)
      expect(helper.admin_nav_active?).to be true
    end

    it 'is not active on non-admin pages' do
      allow(helper).to receive(:controller_path).and_return('organizations/goals')
      allow(helper).to receive(:action_name).and_return('index')

      expect(helper.admin_nav_active?).to be false
      expect(helper.admin_series_current_key).to eq(:directory)
    end
  end
end
