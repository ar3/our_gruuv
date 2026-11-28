# frozen_string_literal: true

module Sms
  # Handles any inbound SMS: interpret known actions, then always text back an OG ack.
  class InboundMessageService
    Result = Struct.new(:ok?, :person, :known_action, :action_description, :reply, :send_result, keyword_init: true)

    def self.call(from:, text:)
      new(from: from, text: text).call
    end

    def initialize(from:, text:)
      @from_raw = from
      @text = text.to_s
      @trimmed = @text.strip
    end

    def call
      phone = PhoneNumberNormalizer.call(@from_raw)
      return Result.new(ok?: false, known_action: false) if phone.blank?

      person = Person.find_by_textable_phone(phone)
      known_action, action_description = interpret_and_apply!(phone)
      reply = build_reply(person: person, known_action: known_action, action_description: action_description)
      send_result = Outbound.send_sms!(
        to_phone: phone,
        message: reply,
        to_id: person&.email.presence || phone
      )

      Result.new(
        ok?: true,
        person: person,
        known_action: known_action,
        action_description: action_description,
        reply: reply,
        send_result: send_result
      )
    end

    private

    def interpret_and_apply!(phone)
      target = parse_target(@trimmed)
      return [false, nil] if target.nil?
      return [false, nil] if target < 1 || target > SmsPingSession::MAX_TARGET

      SmsPingSession.start_or_restart!(from_phone: phone, target_count: target)
      hours = target == 1 ? '1 hour' : "#{target} hours"
      [true, "I'll text you every hour on the hour for the next #{hours}."]
    end

    def parse_target(text)
      return nil unless text.match?(/\A\d+\z/)

      text.to_i
    end

    def build_reply(person:, known_action:, action_description:)
      their_message = @trimmed.presence || '(empty)'

      recognition =
        if person
          "I recognize your number, #{person.casual_name}."
        else
          'I do not recognize your number.'
        end

      know_what =
        if known_action
          "And I know what to do with that response. #{action_description}"
        else
          'And I do not know what to do with that response.'
        end

      "Hey, this is OG, the bot that runs OurGruuv. You texted me #{their_message}. #{recognition} #{know_what}"
    end
  end
end
