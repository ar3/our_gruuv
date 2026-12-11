# frozen_string_literal: true

module Llm
  # Cheap/fast pass: default outcome types for newly authored assignment outcomes.
  # Uses Nova Lite, the cheapest available Bedrock model that classified these types reliably.
  class AssignmentOutcomeTypeClassifier
    # Prompt version: <major>.<YYYYMMDD>.<minor> — see docs/RULES/prompt-versioning.md
    # 1.20261211.0 — initial quantitative / sentiment / activity_or_output defaulting
    PROMPT_VERSION = "1.20261211.0"
    PURPOSE = "assignment_outcome_type_default"

    def self.model_id
      ENV.fetch("ASSIGNMENT_OUTCOME_TYPE_BEDROCK_MODEL_ID") { default_model_id }
    end

    def self.default_model_id
      PurposeDefaults.model_id_for(PURPOSE)
    end

    def self.prompt_version
      PROMPT_VERSION
    end

    def self.call(**kwargs) = new(**kwargs).call

    def initialize(descriptions:, organization_id: nil, triggered_by_teammate_id: nil, parent: nil, model_id: nil)
      @descriptions = Array(descriptions).map { |text| text.to_s.strip }.reject(&:blank?)
      @organization_id = organization_id
      @triggered_by_teammate_id = triggered_by_teammate_id
      @parent = parent
      @model_id = model_id.presence || self.class.model_id
    end

    def call
      return {} if @descriptions.empty?
      return {} if skip_live_call?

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

      parse_types(result.content.to_s)
    rescue StandardError => e
      Rails.logger.warn("AssignmentOutcomeTypeClassifier failed: #{e.message}")
      {}
    end

    def self.heuristic_type(description)
      description.to_s.downcase.match?(/agree:|agrees:/) ? "sentiment" : "quantitative"
    end

    def self.types_for(descriptions, organization_id: nil, parent: nil)
      cleaned = Array(descriptions).map { |text| text.to_s.strip }.reject(&:blank?)
      classified = call(descriptions: cleaned, organization_id: organization_id, parent: parent)
      cleaned.index_with do |description|
        classified[description].presence || heuristic_type(description)
      end
    end

    private

    def skip_live_call?
      Rails.env.test? && !Thread.current[:assignment_outcome_type_classifier_live]
    end

    def system_instructions
      <<~SYS
        You classify OurGruuv Assignment outcome lines into exactly one type:
        - quantitative: measurable result, metric, threshold, rate, count, or observable change in the world
        - sentiment: agreement, Likert-style judgment, or who-agrees signal
        - activity_or_output: a required activity or output people must do or produce; use sparingly

        Prefer quantitative or sentiment whenever the line can reasonably be read as a result.
        Use activity_or_output only when the line is clearly a required activity or output expectation.

        Respond with ONLY a JSON object (no markdown) shaped like:
        {
          "outcomes": [
            { "description": "exact input line", "outcome_type": "quantitative" }
          ]
        }
      SYS
    end

    def user_prompt
      lines = @descriptions.map.with_index(1) { |text, index| "#{index}. #{text}" }.join("\n")
      <<~USER
        Classify each outcome line:
        #{lines}
      USER
    end

    def parse_types(raw)
      data = JSON.parse(extract_json_object(raw))
      rows = Array(data["outcomes"])
      mapped = {}

      rows.each do |row|
        next unless row.is_a?(Hash)

        description = row["description"].to_s.strip
        outcome_type = row["outcome_type"].to_s.strip
        next if description.blank?
        next unless AssignmentOutcome::TYPES.include?(outcome_type)

        mapped[description] = outcome_type
      end

      mapped
    rescue JSON::ParserError => e
      Rails.logger.warn("AssignmentOutcomeTypeClassifier JSON parse: #{e.message}")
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
