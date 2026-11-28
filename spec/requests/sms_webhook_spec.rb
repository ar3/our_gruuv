# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'POST /sms-webhook', type: :request do
  let(:secret) { 'pingram_whsecret_test' }
  let(:tracking_id) { '019abc12-3456-7890-abcd-ef1234567890' }
  let(:timestamp) { (Time.now.to_f * 1000).to_i.to_s }

  def sign_body(body)
    hex = OpenSSL::HMAC.hexdigest(
      OpenSSL::Digest.new('sha256'),
      secret,
      "#{tracking_id}.#{timestamp}.#{body}"
    )
    "v1,#{hex}"
  end

  def post_webhook(payload_hash, signed: true)
    body = payload_hash.to_json
    headers = { 'CONTENT_TYPE' => 'application/json' }
    if signed
      headers.merge!(
        'X-Pingram-Id' => tracking_id,
        'X-Pingram-Signature' => sign_body(body),
        'X-Pingram-Timestamp' => timestamp
      )
    end
    post '/sms-webhook', params: body, headers: headers
  end

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(Sms::Outbound).to receive(:send_sms!).and_return({ success: true })
  end

  context 'when PINGRAM_WEBHOOK_SECRET is set' do
    before do
      allow(ENV).to receive(:[]).with('PINGRAM_WEBHOOK_SECRET').and_return(secret)
    end

    it 'starts a ping session and replies on SMS_INBOUND with a number' do
      expect {
        post_webhook(
          {
            eventType: 'SMS_INBOUND',
            from: '+14155551234',
            to: '+16505550100',
            text: '3',
            receivedAt: Time.current.iso8601
          }
        )
      }.to change(SmsPingSession, :count).by(1)

      expect(response).to have_http_status(:ok)
      expect(Sms::Outbound).to have_received(:send_sms!).with(
        hash_including(
          to_phone: '+14155551234',
          message: a_string_including('You texted me 3.', 'next 3 hours')
        )
      )
    end

    it 'starts a stepped interval session for A.B' do
      post_webhook(
        {
          eventType: 'SMS_INBOUND',
          from: '+14155551237',
          to: '+16505550100',
          text: '2.3',
          receivedAt: Time.current.iso8601
        }
      )

      expect(response).to have_http_status(:ok)
      session = SmsPingSession.find_by!(from_phone: '+14155551237')
      expect(session.interval_minutes).to eq(20)
      expect(session.target_count).to eq(3)
      expect(Sms::Outbound).to have_received(:send_sms!).with(
        hash_including(message: a_string_including('every 20 minutes, 3 times'))
      )
    end

    it 'replies even when it does not know what to do' do
      post_webhook(
        {
          eventType: 'SMS_INBOUND',
          from: '+14155551235',
          to: '+16505550100',
          text: 'thanks',
          receivedAt: Time.current.iso8601
        }
      )

      expect(response).to have_http_status(:ok)
      expect(SmsPingSession.count).to eq(0)
      expect(Sms::Outbound).to have_received(:send_sms!).with(
        hash_including(message: a_string_including('I do not know what to do'))
      )
    end

    it 'deactivates a session on SMS_UNSUBSCRIBE' do
      SmsPingSession.start_or_restart!(from_phone: '+14155551236', target_count: 4)

      post_webhook(
        {
          eventType: 'SMS_UNSUBSCRIBE',
          from: '+14155551236',
          channel: 'SMS',
          userId: 'user-1'
        }
      )

      expect(response).to have_http_status(:ok)
      expect(SmsPingSession.find_by!(from_phone: '+14155551236')).not_to be_active
    end

    it 'rejects unsigned requests' do
      post_webhook(
        { eventType: 'SMS_INBOUND', from: '+14155551234', text: '2' },
        signed: false
      )

      expect(response).to have_http_status(:unauthorized)
    end
  end

  context 'when PINGRAM_WEBHOOK_SECRET is unset' do
    before do
      allow(ENV).to receive(:[]).with('PINGRAM_WEBHOOK_SECRET').and_return(nil)
    end

    it 'accepts unsigned requests' do
      post_webhook(
        { eventType: 'SMS_INBOUND', from: '+14155559999', text: '2' },
        signed: false
      )

      expect(response).to have_http_status(:ok)
      expect(SmsPingSession.find_by!(from_phone: '+14155559999').target_count).to eq(2)
    end
  end
end
