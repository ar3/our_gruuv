# frozen_string_literal: true

# Pingram (NotificationAPI) inbound SMS webhook at POST /sms-webhook.
class SmsWebhookController < ApplicationController
  skip_before_action :verify_authenticity_token
  before_action :verify_pingram_signature!

  def create
    event_type = payload['eventType'].to_s

    case event_type
    when 'SMS_INBOUND'
      handle_sms_inbound
    when 'SMS_UNSUBSCRIBE'
      handle_sms_unsubscribe
    else
      # Acknowledge other subscribed events without action.
      head :ok
    end
  rescue JSON::ParserError => e
    Rails.logger.error "Pingram webhook: bad JSON - #{e.message}"
    head :bad_request
  rescue => e
    Rails.logger.error "Pingram webhook: #{e.class}: #{e.message}"
    Rails.logger.error e.backtrace.first(10).join("\n")
    head :internal_server_error
  end

  private

  def payload
    @payload ||= JSON.parse(request.raw_post)
  end

  def handle_sms_inbound
    result = Sms::InboundMessageService.call(from: payload['from'], text: payload['text'])
    if result.ok?
      Rails.logger.info(
        "Pingram webhook: inbound from=#{payload['from']} known=#{result.known_action} " \
        "person=#{result.person&.id} send=#{result.send_result&.dig(:success)}"
      )
    else
      Rails.logger.info "Pingram webhook: ignored inbound from=#{payload['from']}"
    end
    head :ok
  end

  def handle_sms_unsubscribe
    phone = PhoneNumberNormalizer.call(payload['from'])
    if phone.present?
      SmsPingSession.find_by(from_phone: phone)&.deactivate!
    end
    head :ok
  end

  def verify_pingram_signature!
    secret = ENV['PINGRAM_WEBHOOK_SECRET'].to_s
    if secret.blank?
      Rails.logger.warn 'Pingram webhook: PINGRAM_WEBHOOK_SECRET unset; accepting unsigned request'
      return
    end

    result = Pingram::WebhookVerifier.verify!(
      raw_body: request.raw_post,
      tracking_id: request.headers['X-Pingram-Id'],
      signature: request.headers['X-Pingram-Signature'],
      timestamp: request.headers['X-Pingram-Timestamp'],
      secret: secret
    )
    return if result.ok?

    Rails.logger.warn "Pingram webhook: auth failed (#{result.error})"
    head :unauthorized
  end
end
