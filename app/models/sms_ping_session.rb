# frozen_string_literal: true

# Tracks an inbound "text us a number Y" experiment: hourly "Ping X of Y" replies.
class SmsPingSession < ApplicationRecord
  MAX_TARGET = 168 # one week of hourly pings

  validates :from_phone, presence: true, uniqueness: true
  validates :target_count, presence: true,
                           numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_TARGET }
  validates :next_ping, presence: true,
                        numericality: { only_integer: true, greater_than: 0 }

  scope :active, -> { where(active: true) }

  def self.start_or_restart!(from_phone:, target_count:)
    phone = PhoneNumberNormalizer.call(from_phone)
    raise ArgumentError, 'from_phone required' if phone.blank?

    session = find_or_initialize_by(from_phone: phone)
    session.assign_attributes(
      target_count: target_count,
      next_ping: 1,
      active: true,
      last_pinged_at: nil
    )
    session.save!
    session
  end

  def deactivate!
    update!(active: false)
  end

  def message_for_current_ping
    "Ping #{next_ping} of #{target_count}"
  end

  def advance_after_ping!
    if next_ping >= target_count
      update!(active: false, last_pinged_at: Time.current, next_ping: next_ping + 1)
    else
      update!(next_ping: next_ping + 1, last_pinged_at: Time.current)
    end
  end
end
