# frozen_string_literal: true

module HealthNudges
  # Non-LLM plain-text main body for Overall Health nudges (char-budgeted for Slack).
  class SuggestedBody
    # Slack section mrkdwn hard limit is 3000; leave headroom for safety.
    MAX_CHARS = 2800

    def self.call(message:, people: [])
      new(message: message, people: people).call
    end

    def initialize(message:, people: [])
      @message = message
      @people = Array(people)
      @waiting_by_teammate_id = load_waiting_states
    end

    def call
      header = [
        @message.suggested_greeting_line,
        "",
        @message.suggested_summary_line_plain,
        "",
        @message.suggested_closing_line
      ].join("\n")

      employee_block = employee_sentences
      body =
        if employee_block.present?
          "#{header}\n\n#{employee_block}"
        else
          header
        end

      truncate_to_limit(body)
    end

    private

    def employee_sentences
      ranked = @people.sort_by do |person|
        [
          EngagementHealth.status_severity_rank(person[:worst_status]),
          person[:name].to_s.downcase
        ]
      end

      lines = []
      ranked.each do |person|
        sentence = sentence_for(person)
        next if sentence.blank?

        candidate = lines.empty? ? sentence : "#{lines.join("\n")}\n#{sentence}"
        # Prefer fitting as many people as possible under MAX_CHARS with header reserved.
        break if candidate.length > (MAX_CHARS - 400) && lines.any?

        lines << sentence
      end
      lines.join("\n")
    end

    def sentence_for(person)
      name = person[:name].presence || "Teammate"
      attention = Array(person[:attention_items]).reject { |a| a[:category].to_s == "pending_health" }
      if attention.empty?
        return "#{name}: all health signals look steady — keep the cadence going."
      end

      focus = focus_items(attention)
      bit = bit_for(focus)
      return "#{name}: all health signals look steady — keep the cadence going." if bit.blank?

      bit = with_clarity_waiting_clause(person, focus, bit, name)
      "#{name}: #{bit}"
    end

    def with_clarity_waiting_clause(person, focus, bit, name)
      return bit unless clarity_waiting_applicable?(focus)

      teammate_id = person[:teammate_id] || person[:teammate]&.id
      state = @waiting_by_teammate_id[teammate_id]
      clause = ClarityWaitingState.suggested_clause(state, employee_name: name)
      return bit if clause.blank?

      insert_waiting_clause(bit, clause)
    end

    def clarity_waiting_applicable?(focus)
      return false unless focus[:category].to_s == EngagementHealth::CATEGORY_REQUIRED_CLARITY

      @message.health_object.in?(%w[protect_flow check_ins_health])
    end

    def insert_waiting_clause(bit, clause)
      if bit.include?(" — can we get")
        bit.sub(" — can we get", " — #{clause} — can we get")
      elsif bit.end_with?(".")
        "#{bit[0..-2]} — #{clause}."
      else
        "#{bit} — #{clause}"
      end
    end

    def load_waiting_states
      return {} unless @message.health_object.in?(%w[protect_flow check_ins_health])

      ids = @people.map { |person| person[:teammate_id] || person[:teammate]&.id }.compact
      ClarityWaitingState.by_teammate_id(organization: @message.organization, teammate_ids: ids)
    end

    # One most-important signal per teammate (severity + category priority ordered).
    # Clarity Needs Attention still outranks everything when present.
    def focus_items(attention)
      clarity_na = attention.find do |item|
        item[:category].to_s == EngagementHealth::CATEGORY_REQUIRED_CLARITY &&
          item[:status].to_s == EngagementHealth::NEEDS_ATTENTION
      end
      return clarity_na if clarity_na

      attention.first
    end

    def bit_for(item)
      prose = opportunity_prose(item[:opportunity])
      return prose if prose.present?

      label = item[:short_title].presence || item[:title]
      status = item[:status_label].presence || EngagementHealth::STATUS_LABELS[item[:status]]
      return nil if label.blank?

      "focus on #{label} (#{status})."
    end

    def opportunity_prose(opportunity)
      return nil if opportunity.blank?

      hash = opportunity.is_a?(Hash) ? opportunity.with_indifferent_access : nil
      return nil unless hash

      text = "#{hash[:before]}#{hash[:link_text]}#{hash[:after]}".to_s.gsub(/\s+/, " ").strip
      text.presence
    end

    def truncate_to_limit(body)
      return body if body.length <= MAX_CHARS

      trimmed = body[0, MAX_CHARS - 20]
      cut = trimmed.rindex("\n") || (MAX_CHARS - 20)
      "#{trimmed[0, cut].rstrip}\n…(trimmed for Slack)"
    end
  end
end
