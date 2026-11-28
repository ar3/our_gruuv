# frozen_string_literal: true

module Sms
  # Every hour: send "Ping X of Y" for each active SmsPingSession, then advance.
  class SendHourlyPingsJob < ApplicationJob
    queue_as :default

    def perform
      SmsPingSession.active.find_each do |session|
        send_ping(session)
      end
    end

    private

    def send_ping(session)
      message = session.message_for_current_ping
      result = Outbound.send_sms!(to_phone: session.from_phone, message: message)

      if result[:success]
        session.advance_after_ping!
      else
        Rails.logger.warn "#{self.class.name}: failed for #{session.from_phone}: #{result[:error]}"
      end
    rescue => e
      Rails.logger.error "#{self.class.name}: error for session #{session.id}: #{e.message}"
      Sentry.capture_exception(e)
    end
  end
end
