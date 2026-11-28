# frozen_string_literal: true

module Pingram
  # Verifies Pingram (NotificationAPI) webhook HMAC-SHA256 signatures.
  # Signed payload: trackingId + "." + timestamp + "." + rawBody
  # Header signature format: "v1,{hex}"
  class WebhookVerifier
    TOLERANCE_SECONDS = 300

    Result = Struct.new(:ok?, :error, keyword_init: true)

    def self.verify!(raw_body:, tracking_id:, signature:, timestamp:, secret:)
      new(
        raw_body: raw_body,
        tracking_id: tracking_id,
        signature: signature,
        timestamp: timestamp,
        secret: secret
      ).verify!
    end

    def initialize(raw_body:, tracking_id:, signature:, timestamp:, secret:)
      @raw_body = raw_body.to_s
      @tracking_id = tracking_id.to_s
      @signature = signature.to_s
      @timestamp = timestamp.to_s
      @secret = secret.to_s
    end

    def verify!
      return Result.new(ok?: false, error: 'missing_secret') if @secret.blank?
      return Result.new(ok?: false, error: 'missing_headers') if @tracking_id.blank? || @signature.blank? || @timestamp.blank?
      return Result.new(ok?: false, error: 'expired') unless timestamp_fresh?
      return Result.new(ok?: false, error: 'bad_signature_format') unless @signature.start_with?('v1,')

      expected = OpenSSL::HMAC.hexdigest(
        OpenSSL::Digest.new('sha256'),
        @secret,
        "#{@tracking_id}.#{@timestamp}.#{@raw_body}"
      )
      provided = @signature.delete_prefix('v1,')

      if ActiveSupport::SecurityUtils.secure_compare(expected, provided)
        Result.new(ok?: true, error: nil)
      else
        Result.new(ok?: false, error: 'signature_mismatch')
      end
    end

    private

    def timestamp_fresh?
      ts_ms = Integer(@timestamp)
      age_seconds = (Time.now.to_f * 1000 - ts_ms).abs / 1000.0
      age_seconds <= TOLERANCE_SECONDS
    rescue ArgumentError, TypeError
      false
    end
  end
end
