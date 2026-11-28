# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Pingram::WebhookVerifier do
  let(:secret) { 'pingram_whsecret_test' }
  let(:tracking_id) { '0192a1b2-c3d4-5e6f-7890-abcd1234ef56' }
  let(:timestamp) { (Time.now.to_f * 1000).to_i.to_s }
  let(:raw_body) { '{"eventType":"SMS_INBOUND","text":"3"}' }

  def signature_for(body: raw_body, id: tracking_id, ts: timestamp)
    hex = OpenSSL::HMAC.hexdigest(
      OpenSSL::Digest.new('sha256'),
      secret,
      "#{id}.#{ts}.#{body}"
    )
    "v1,#{hex}"
  end

  it 'accepts a valid signature' do
    result = described_class.verify!(
      raw_body: raw_body,
      tracking_id: tracking_id,
      signature: signature_for,
      timestamp: timestamp,
      secret: secret
    )
    expect(result.ok?).to eq(true)
  end

  it 'rejects a mismatched signature' do
    result = described_class.verify!(
      raw_body: raw_body,
      tracking_id: tracking_id,
      signature: 'v1,deadbeef',
      timestamp: timestamp,
      secret: secret
    )
    expect(result.ok?).to eq(false)
    expect(result.error).to eq('signature_mismatch')
  end

  it 'rejects expired timestamps' do
    old_ts = ((Time.now.to_f - 600) * 1000).to_i.to_s
    result = described_class.verify!(
      raw_body: raw_body,
      tracking_id: tracking_id,
      signature: signature_for(ts: old_ts),
      timestamp: old_ts,
      secret: secret
    )
    expect(result.ok?).to eq(false)
    expect(result.error).to eq('expired')
  end
end
