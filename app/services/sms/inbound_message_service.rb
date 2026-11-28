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
      known_action, action_description = interpret_and_apply!(phone, person: person)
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

    def interpret_and_apply!(phone, person:)
      command = @trimmed.downcase

      return cancel_pings!(phone) if command == 'cancel pings' || command == 'cancel ping'
      return status_report(phone, person) if @trimmed == '?'

      parsed = parse_ping_command(@trimmed)
      return [false, nil] if parsed.nil?

      SmsPingSession.start_or_restart!(
        from_phone: phone,
        target_count: parsed[:target_count],
        interval_minutes: parsed[:interval_minutes]
      )
      [true, action_description_for(parsed)]
    end

    def cancel_pings!(phone)
      session = SmsPingSession.find_by(from_phone: phone, active: true)
      if session
        session.deactivate!
        [true, "I've cancelled your active pings."]
      else
        [true, "You don't have any active pings to cancel."]
      end
    end

    def status_report(phone, person)
      parts = []

      session = SmsPingSession.find_by(from_phone: phone, active: true)
      if session
        remaining = session.target_count - session.next_ping + 1
        interval = describe_interval(session.interval_minutes)
        parts << "Active ping: next is Ping #{session.next_ping} of #{session.target_count}, every #{interval} (#{remaining} left). #{describe_next_arrival(session, person)}."
      else
        parts << 'You have no active pings.'
      end

      if person
        parts << "Your name is #{person.casual_name}."
        companies = person.available_companies.map(&:display_name)
        parts << if companies.empty?
                   "I don't have a company for you."
                 elsif companies.one?
                   "Your company is #{companies.first}."
                 else
                   "Your companies are #{companies.to_sentence}."
                 end
      else
        parts << "I don't have your name or company."
      end

      [true, parts.join(' ')]
    end

    # "5" → every 60 minutes, 5 times
    # "2.3" → every 20 minutes, 3 times (first number = 10-minute increments)
    def parse_ping_command(text)
      if (match = text.match(/\A(\d+)\.(\d+)\z/))
        units = match[1].to_i
        count = match[2].to_i
        return nil if units < 1 || count < 1 || count > SmsPingSession::MAX_TARGET

        interval = units * SmsPingSession::INTERVAL_STEP_MINUTES
        return nil if interval > SmsPingSession::MAX_INTERVAL_MINUTES

        { interval_minutes: interval, target_count: count, stepped: true }
      elsif text.match?(/\A\d+\z/)
        count = text.to_i
        return nil if count < 1 || count > SmsPingSession::MAX_TARGET

        { interval_minutes: 60, target_count: count, stepped: false }
      end
    end

    def action_description_for(parsed)
      count = parsed[:target_count]
      times = count == 1 ? '1 time' : "#{count} times"

      if parsed[:stepped]
        "I'll text you every #{describe_interval(parsed[:interval_minutes])}, #{times}."
      else
        hours = count == 1 ? '1 hour' : "#{count} hours"
        "I'll text you every hour on the hour for the next #{hours}."
      end
    end

    def describe_interval(minutes)
      minutes == 1 ? '1 minute' : "#{minutes} minutes"
    end

    def describe_next_arrival(session, person)
      now = Time.current
      next_at = session.next_ping_at
      tz_name = person&.timezone.presence || 'America/New_York'
      local = next_at.in_time_zone(tz_name)
      clock = local.strftime('%-l:%M %p %Z')

      if next_at <= now
        "Expect the next one any minute now (it was due around #{clock})"
      else
        minutes_left = ((next_at - now) / 60.0).ceil
        relative = minutes_left == 1 ? 'about 1 minute' : "about #{minutes_left} minutes"
        "Expect the next one in #{relative} (around #{clock})"
      end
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
