# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TerminologyHelper, type: :helper do
  describe 'clarity check-in labels' do
    it 'returns Clarity Check-Ins' do
      expect(helper.clarity_hub_label).to eq('Clarity Check-Ins')
    end

    it 'returns bulk clarity check-in label' do
      expect(helper.bulk_clarity_check_in_label).to eq('Bulk clarity check-in')
    end

    it 'returns switch-to-bulk label' do
      expect(helper.switch_to_bulk_clarity_check_in_label).to eq('Check in in bulk')
    end

    it 'interpolates review together count' do
      expect(helper.review_clarity_check_ins_together_label(count: 3)).to eq(
        'Review 3 clarity check-ins together'
      )
    end
  end

  describe 'confidence check labels' do
    it 'returns confidence check mode' do
      expect(helper.confidence_check_mode_label).to eq('Confidence check mode')
    end

    it 'returns save confidence check' do
      expect(helper.save_confidence_check_label).to eq('Save confidence check')
      expect(helper.update_confidence_label).to eq('Update confidence')
    end

    it 'interpolates last confidence check ago' do
      expect(helper.last_confidence_check_ago_label(time: '2 days')).to eq(
        'Last confidence check 2 days ago'
      )
    end
  end

  describe '1:1 labels' do
    it 'returns One Clarity Action for weekly_1_1 without check-in' do
      expect(helper.weekly_1_1_label).to eq('One Clarity Action')
      expect(helper.one_clarity_action_label).to eq('One Clarity Action')
      expect(helper.weekly_1_1_label).not_to include('check-in')
    end

    it 'returns My One Clarity Action for the hub label' do
      expect(helper.one_on_one_hub_label).to eq('My One Clarity Action')
      expect(helper.open_one_on_one_hub_label).to eq('Open My One Clarity Action')
      expect(helper.back_to_one_on_one_hub_label).to eq('Back to My One Clarity Action')
    end

    it "uses My One Clarity Action for self and {casual}'s One Clarity Action for others" do
      org = create(:organization)
      self_person = create(:person, first_name: 'Self')
      other_person = create(:person, first_name: 'Alex')
      viewer = create(:company_teammate, person: self_person, organization: org)
      other = create(:company_teammate, person: other_person, organization: org)
      other_label = "#{other_person.casual_name}'s One Clarity Action"

      expect(helper.one_thing_label_for(viewer, viewer: viewer)).to eq('My One Clarity Action')
      expect(helper.one_thing_label_for(other, viewer: viewer)).to eq(other_label)
      expect(helper.open_one_thing_label_for(other, viewer: viewer)).to eq("Open #{other_label}")
      expect(helper.back_to_one_thing_label_for(other, viewer: viewer)).to eq("Back to #{other_label}")
    end
  end

  describe '#terminology' do
    it 'loads every key defined under en.terminology' do
      keys = I18n.t('terminology').keys
      expect(keys).not_to be_empty
      keys.each do |key|
        expect(I18n.t("terminology.#{key}")).to be_present
      end
    end
  end
end
