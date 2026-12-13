# frozen_string_literal: true

module Llm
  # Classifies required_activities lines for blob migration:
  # activity_or_output (→ outcome) vs leftover (→ handbook doc).
  class AssignmentBlobLineClassifier
    # Prompt version: <major>.<YYYYMMDD>.<minor> — see docs/RULES/prompt-versioning.md
    # 1.20261212.0 — initial activity vs leftover disposition for blob migration
    PROMPT_VERSION = "1.20261212.0"
    PURPOSE = "assignment_blob_line_disposition"
    DISPOSITIONS = %w[activity_or_output leftover].freeze

    ACTION_OPENERS = %w[
      write run publish ship conduct create update review schedule host facilitate send track
      maintain build deploy draft document monitor coordinate prepare deliver produce
      manage lead own drive support coach train mentor interview onboard hire archive
      triage escalate resolve close open answer respond reply post share sync meet present demo
      test verify validate audit inspect analyze report summarize compile collect gather
      organize plan prioritize route assign approve reject merge release launch announce
      refine develop design implement configure setup check keep ensure make help
      work partner collaborate communicate attend participate provide handle complete cascade
      translate outline identify establish secure map set define execute give aim
      hold join represent advocate champion experiment capture evolve act
    ].freeze

    WEAK_ONLY_MARKERS = [
      /\Awe believe\b/i,
      /\Aour mission\b/i,
      /\Athe goal of this\b/i,
      /\Athis assignment exists to\b/i,
      /\Aemployees deserve\b/i,
      /\Ayou keep the company\b/i
    ].freeze

    def self.model_id
      ENV.fetch("ASSIGNMENT_BLOB_LINE_BEDROCK_MODEL_ID") { default_model_id }
    end

    def self.default_model_id
      PurposeDefaults.model_id_for(PURPOSE)
    end

    def self.prompt_version
      PROMPT_VERSION
    end

    def self.call(**kwargs) = new(**kwargs).call

    def initialize(lines:, organization_id: nil, triggered_by_teammate_id: nil, parent: nil, model_id: nil)
      @lines = Array(lines).map { |text| text.to_s.strip }.reject(&:blank?)
      @organization_id = organization_id
      @triggered_by_teammate_id = triggered_by_teammate_id
      @parent = parent
      @model_id = model_id.presence || self.class.model_id
    end

    def call
      return {} if @lines.empty?
      return heuristic_map if skip_live_call?

      result = Client.call(
        purpose: PURPOSE,
        model_id: @model_id,
        system_instructions: system_instructions,
        user_prompt: user_prompt,
        organization_id: @organization_id,
        triggered_by_teammate_id: @triggered_by_teammate_id,
        parent: @parent,
        prompt_version: self.class.prompt_version
      )

      mapped = parse_dispositions(result.content.to_s)
      @lines.index_with { |line| mapped[line].presence || self.class.heuristic_disposition(line) }
    rescue StandardError => e
      Rails.logger.warn("AssignmentBlobLineClassifier failed: #{e.message}")
      heuristic_map
    end

    def self.dispositions_for(lines, organization_id: nil, parent: nil)
      cleaned = Array(lines).map { |text| text.to_s.strip }.reject(&:blank?)
      call(lines: cleaned, organization_id: organization_id, parent: parent)
    end

    def self.heuristic_disposition(line)
      looks_like_action?(line) ? "activity_or_output" : "leftover"
    end

    def self.looks_like_action?(line)
      cleaned = line.to_s.strip
      return false if cleaned.length < 6
      return false if WEAK_ONLY_MARKERS.any? { |re| cleaned.match?(re) }

      if cleaned.length > 160 && cleaned.match?(/\b(culture|mindset|pulse|perspective|voice)\b/i) &&
         !cleaned.match?(/\b(meeting|report|ticket|doc|content|campaign|interview|demo|standup|retro|checklist|channel|request|framework|playbook)\b/i)
        return false
      end

      first = cleaned.split(/[\s\/(,:\-—]+/).first.to_s.downcase.gsub(/[^a-z]/, "")
      return true if ACTION_OPENERS.include?(first)
      return true if cleaned.match?(/\A(bi-)?weekly\b/i)
      return true if cleaned.match?(/\A\d+\+?\s/)

      if cleaned.length <= 180 && cleaned.match?(/\b(write|draft|publish|update|run|host|review|create|maintain|ship|send|post|triage|monitor|attend|facilitate|deliver|own|build|map|track|execute|schedule|coordinate|compile|organize|handle|provide|identify|outline|participate|interview|resolve|escalate|announce|deploy|configure|support|coach|train|mentor)\b/i)
        return true
      end

      false
    end

    private

    def skip_live_call?
      Rails.env.test? && !Thread.current[:assignment_blob_line_classifier_live]
    end

    def heuristic_map
      @lines.index_with { |line| self.class.heuristic_disposition(line) }
    end

    def system_instructions
      <<~SYS
        You classify lines from an Assignment's required_activities blob for migration.

        For each line, choose exactly one disposition:
        - activity_or_output: a concrete required activity or output someone must do or produce (imperative, observable work)
        - leftover: philosophy, vibe, quotes, level notes, mission prose, or anything that is not a clear required activity/output

        Prefer leftover when unsure. Do not invent new wording; return the exact input line.

        Respond with ONLY a JSON object (no markdown) shaped like:
        {
          "lines": [
            { "line": "exact input line", "disposition": "activity_or_output" }
          ]
        }
      SYS
    end

    def user_prompt
      numbered = @lines.map.with_index(1) { |text, index| "#{index}. #{text}" }.join("\n")
      <<~USER
        Classify each required_activities line:
        #{numbered}
      USER
    end

    def parse_dispositions(raw)
      data = JSON.parse(extract_json_object(raw))
      mapped = {}

      Array(data["lines"]).each do |row|
        next unless row.is_a?(Hash)

        line = row["line"].to_s.strip
        disposition = row["disposition"].to_s.strip
        next if line.blank?
        next unless DISPOSITIONS.include?(disposition)

        mapped[line] = disposition
      end

      mapped
    rescue JSON::ParserError => e
      Rails.logger.warn("AssignmentBlobLineClassifier JSON parse: #{e.message}")
      {}
    end

    def extract_json_object(raw)
      text = raw.to_s.strip
      if (match = text.match(/\{.*\}/m))
        match[0]
      else
        "{}"
      end
    end
  end
end
