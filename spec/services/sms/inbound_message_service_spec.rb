# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Sms::InboundMessageService do
  before do
    allow(Sms::Outbound).to receive(:send_sms!).and_return({ success: true })
  end

  it 'starts a ping session for an integer and explains the plan' do
    result = described_class.call(from: '+15551230001', text: '5')

    expect(result.ok?).to eq(true)
    expect(result.known_action).to eq(true)
    expect(SmsPingSession.find_by!(from_phone: '+15551230001').target_count).to eq(5)
    expect(result.reply).to include('You texted me 5.')
    expect(result.reply).to include('I do not recognize your number.')
    expect(result.reply).to include('I know what to do with that response.')
    expect(result.reply).to include("I'll text you every hour on the hour for the next 5 hours.")
    expect(Sms::Outbound).to have_received(:send_sms!).with(
      hash_including(to_phone: '+15551230001', message: result.reply)
    )
  end

  it 'recognizes a known person by phone' do
    person = create(:person, preferred_name: 'Alex', unique_textable_phone_number: '+15551230002')

    result = described_class.call(from: '+15551230002', text: 'hello')

    expect(result.person).to eq(person)
    expect(result.known_action).to eq(false)
    expect(result.reply).to include('You texted me hello.')
    expect(result.reply).to include('I recognize your number, Alex.')
    expect(result.reply).to include('I do not know what to do with that response.')
  end

  it 'does not start a session for non-numeric text' do
    described_class.call(from: '+15551230003', text: 'thanks')

    expect(SmsPingSession.count).to eq(0)
  end
end
