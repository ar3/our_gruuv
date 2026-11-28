# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SmsPingSession, type: :model do
  describe '.start_or_restart!' do
    it 'creates an active session at ping 1' do
      session = described_class.start_or_restart!(
        from_phone: '+15551234567',
        target_count: 3,
        interval_minutes: 15
      )

      expect(session).to be_persisted
      expect(session.from_phone).to eq('+15551234567')
      expect(session.target_count).to eq(3)
      expect(session.interval_minutes).to eq(15)
      expect(session.next_ping).to eq(1)
      expect(session).to be_active
    end

    it 'restarts an existing session for the same phone' do
      first = described_class.start_or_restart!(from_phone: '5551234567', target_count: 2)
      first.update!(next_ping: 2, last_pinged_at: 1.hour.ago)

      second = described_class.start_or_restart!(
        from_phone: '+15551234567',
        target_count: 5,
        interval_minutes: 15
      )

      expect(second.id).to eq(first.id)
      expect(second.target_count).to eq(5)
      expect(second.interval_minutes).to eq(15)
      expect(second.next_ping).to eq(1)
      expect(second.last_pinged_at).to be_nil
      expect(second).to be_active
    end
  end

  describe '#next_ping_at' do
    it 'is interval_minutes after created_at when never pinged' do
      session = described_class.start_or_restart!(
        from_phone: '+15550004444',
        target_count: 2,
        interval_minutes: 15
      )

      expect(session.next_ping_at).to be_within(1.second).of(session.created_at + 15.minutes)
    end

    it 'is interval_minutes after last_pinged_at when pinged' do
      session = described_class.start_or_restart!(
        from_phone: '+15550005555',
        target_count: 3,
        interval_minutes: 15
      )
      pinged_at = 10.minutes.ago
      session.update!(last_pinged_at: pinged_at, next_ping: 2)

      expect(session.next_ping_at).to be_within(1.second).of(pinged_at + 15.minutes)
    end
  end

  describe '#due_for_ping?' do
    it 'is not due until the interval has elapsed since create' do
      session = described_class.start_or_restart!(
        from_phone: '+15550004444',
        target_count: 2,
        interval_minutes: 15
      )

      expect(session.due_for_ping?(session.created_at + 14.minutes)).to eq(false)
      expect(session.due_for_ping?(session.created_at + 15.minutes)).to eq(true)
    end

    it 'uses last_pinged_at after a ping' do
      session = described_class.start_or_restart!(
        from_phone: '+15550005555',
        target_count: 3,
        interval_minutes: 15
      )
      session.update!(last_pinged_at: 10.minutes.ago, next_ping: 2)

      expect(session.due_for_ping?(Time.current)).to eq(false)
      expect(session.due_for_ping?(6.minutes.from_now)).to eq(true)
    end
  end

  describe '#advance_after_ping!' do
    it 'increments next_ping while active' do
      session = described_class.start_or_restart!(from_phone: '+15550001111', target_count: 3)

      session.advance_after_ping!

      expect(session.reload.next_ping).to eq(2)
      expect(session).to be_active
      expect(session.last_pinged_at).to be_present
    end

    it 'deactivates after the final ping' do
      session = described_class.start_or_restart!(from_phone: '+15550002222', target_count: 2)
      session.update!(next_ping: 2)

      session.advance_after_ping!

      expect(session.reload).not_to be_active
      expect(session.next_ping).to eq(3)
    end
  end

  describe '#message_for_current_ping' do
    it 'formats Ping X of Y' do
      session = described_class.start_or_restart!(from_phone: '+15550003333', target_count: 4)
      session.update!(next_ping: 2)

      expect(session.message_for_current_ping).to eq('Ping 2 of 4')
    end
  end
end
