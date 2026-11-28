# frozen_string_literal: true

module Sms
  # Shared NotificationAPI (Pingram) send helper for inbound-reply / ping SMS.
  module Outbound
    NOTIFICATION_TYPE = 'sms_response'

    module_function

    def send_sms!(to_phone:, message:, to_id: nil)
      client_id = ENV['NOTIFICATION_API_CLIENT_ID']
      client_secret = ENV['NOTIFICATION_API_CLIENT_SECRET']
      return { success: false, error: 'SMS is not configured.' } if client_id.blank? || client_secret.blank?

      phone = PhoneNumberNormalizer.call(to_phone)
      return { success: false, error: 'missing_phone' } if phone.blank?

      service = NotificationApiService.new(client_id: client_id, client_secret: client_secret)
      service.send_notification(
        type: NOTIFICATION_TYPE,
        to: { id: to_id.presence || phone, number: phone },
        sms: { message: message }
      )
    end
  end
end
