# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Sms::SendDuePingsJob, type: :job do
  before do
    allow(Sms::Outbound).to receive(:send_sms!).and_return({ success: true })
  end

  it 'sends Ping X of Y when due and advances the session' do
    session = SmsPingSession.start_or_restart!(
      from_phone: '+15559870001',
      target_count: 3,
      interval_minutes: 15
    )
    session.update_columns(created_at: 16.minutes.ago, updated_at: 16.minutes.ago)

    described_class.perform_now

    expect(Sms::Outbound).to have_received(:send_sms!).with(
      to_phone: '+15559870001',
      message: 'Ping 1 of 3'
    )
    expect(session.reload.next_ping).to eq(2)
    expect(session).to be_active
  end

  it 'skips sessions that are not due yet' do
    SmsPingSession.start_or_restart!(
      from_phone: '+15559870005',
      target_count: 2,
      interval_minutes: 15
    )

    described_class.perform_now

    expect(Sms::Outbound).not_to have_received(:send_sms!)
  end

  it 'deactivates after the last ping' do
    session = SmsPingSession.start_or_restart!(from_phone: '+15559870002', target_count: 1)
    session.update_columns(created_at: 61.minutes.ago, updated_at: 61.minutes.ago)

    described_class.perform_now

    expect(session.reload).not_to be_active
  end

  it 'does not advance when send fails' do
    session = SmsPingSession.start_or_restart!(from_phone: '+15559870003', target_count: 2)
    session.update_columns(created_at: 61.minutes.ago, updated_at: 61.minutes.ago)
    allow(Sms::Outbound).to receive(:send_sms!).and_return({ success: false, error: 'boom' })

    described_class.perform_now

    expect(session.reload.next_ping).to eq(1)
    expect(session).to be_active
  end

  it 'skips inactive sessions' do
    session = SmsPingSession.start_or_restart!(from_phone: '+15559870004', target_count: 2)
    session.update_columns(created_at: 61.minutes.ago, updated_at: 61.minutes.ago)
    session.deactivate!

    described_class.perform_now

    expect(Sms::Outbound).not_to have_received(:send_sms!)
  end
end
