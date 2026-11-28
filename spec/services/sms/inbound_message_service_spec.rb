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
    session = SmsPingSession.find_by!(from_phone: '+15551230001')
    expect(session.target_count).to eq(5)
    expect(session.interval_minutes).to eq(60)
    expect(result.reply).to include('You texted me 5.')
    expect(result.reply).to include('I do not recognize your number.')
    expect(result.reply).to include('I know what to do with that response.')
    expect(result.reply).to include("I'll text you every hour on the hour for the next 5 hours.")
    expect(Sms::Outbound).to have_received(:send_sms!).with(
      hash_including(to_phone: '+15551230001', message: result.reply)
    )
  end

  it 'starts a stepped interval session for A.B' do
    result = described_class.call(from: '+15551230004', text: '2.3')

    expect(result.known_action).to eq(true)
    session = SmsPingSession.find_by!(from_phone: '+15551230004')
    expect(session.interval_minutes).to eq(20)
    expect(session.target_count).to eq(3)
    expect(result.reply).to include('You texted me 2.3.')
    expect(result.reply).to include("I'll text you every 20 minutes, 3 times.")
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

  it 'cancels active pings' do
    SmsPingSession.start_or_restart!(from_phone: '+15551230005', target_count: 4, interval_minutes: 15)

    result = described_class.call(from: '+15551230005', text: 'cancel pings')

    expect(result.known_action).to eq(true)
    expect(SmsPingSession.find_by!(from_phone: '+15551230005')).not_to be_active
    expect(result.reply).to include("I've cancelled your active pings.")
  end

  it 'reports status for ? including active ping, next arrival, name, and company' do
    person = create(
      :person,
      preferred_name: 'Alex',
      unique_textable_phone_number: '+15551230006',
      timezone: 'America/New_York'
    )
    organization = create(:organization, :company, name: 'Acme Co')
    create(:company_teammate, :unassigned_employee, person: person, organization: organization)
    session = SmsPingSession.start_or_restart!(from_phone: '+15551230006', target_count: 3, interval_minutes: 15)
    session.update!(next_ping: 2, last_pinged_at: 5.minutes.ago)

    result = described_class.call(from: '+15551230006', text: '?')

    expect(result.known_action).to eq(true)
    expect(result.reply).to include('You texted me ?.')
    expect(result.reply).to include('Active ping: next is Ping 2 of 3, every 15 minutes (2 left).')
    expect(result.reply).to match(/Expect the next one in about \d+ minutes \(around .+\)/)
    expect(result.reply).to include('Your name is Alex.')
    expect(result.reply).to include('Your company is Acme Co.')
  end

  it 'reports no active pings for ? when none exist' do
    result = described_class.call(from: '+15551230007', text: '?')

    expect(result.known_action).to eq(true)
    expect(result.reply).to include('You have no active pings.')
    expect(result.reply).to include("I don't have your name or company.")
  end
end
