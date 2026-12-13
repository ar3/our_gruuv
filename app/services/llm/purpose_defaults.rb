# frozen_string_literal: true

module Llm
  # Effort and callable Bedrock model for each purpose.
  module PurposeDefaults
    OPUS_46_FOUNDATION_SUFFIX = "anthropic.claude-opus-4-6-v1"
    SONNET_46_FOUNDATION_SUFFIX = "anthropic.claude-sonnet-4-6"
    HAIKU_55_FOUNDATION_SUFFIX = "anthropic.claude-haiku-5-5"
    NOVA_LITE_FOUNDATION_SUFFIX = "amazon.nova-lite-v1:0"

    OPUS_46_PURPOSES = %w[
      ask_og
      no_results_ask_og_offer
      check_in_period_brief
      protect_flow_nudge
      ogo_quality
      feedback_request_question_clarity
      ability_clarity
      assignment_clarity
      position_clarity
      teammate_growth
      seat_suggestion
      position_change_eligibility
      position_change_eligibility_manager_overlay
      position_change_eligibility_teammate_overlay
    ].freeze

    SONNET_46_PURPOSES = %w[
      abilities_hr_enrich
      abilities_hr_match
      transcript_chunk
      teammate_resolve
      slack_chunk
      transcript_cue_ratings
      transcript_cue_first_pass
      progressive_outcome_title_default
      ogo_consult_prompt_debug
    ].freeze

    HAIKU_55_PURPOSES = %w[].freeze

    # Cheapest available Bedrock model that classified outcome types correctly.
    # Haiku 5.5 is priced in-app but is not enabled on this account.
    NOVA_LITE_PURPOSES = %w[
      assignment_outcome_type_default
      assignment_blob_line_disposition
    ].freeze

    EFFORT_BY_PURPOSE = {
      "ask_og" => "medium",
      "no_results_ask_og_offer" => "medium",
      "check_in_period_brief" => "medium",
      "protect_flow_nudge" => "medium",
      "ogo_quality" => "medium",
      "feedback_request_question_clarity" => "medium",
      "ability_clarity" => "medium",
      "assignment_clarity" => "medium",
      "position_clarity" => "medium",
      "teammate_growth" => "medium",
      "abilities_hr_enrich" => "medium",
      "abilities_hr_match" => "medium",
      "transcript_chunk" => "medium",
      "teammate_resolve" => "low",
      "slack_chunk" => "low",
      "transcript_cue_ratings" => "low",
      "assignment_outcome_type_default" => "low",
      "assignment_blob_line_disposition" => "low",
      "seat_suggestion" => "low",
      "position_change_eligibility" => "medium",
      "position_change_eligibility_manager_overlay" => "medium",
      "position_change_eligibility_teammate_overlay" => "medium"
    }.freeze

    module_function

    def effort_for(purpose)
      EFFORT_BY_PURPOSE[purpose.to_s]
    end

    def supports_effort?(model_id)
      model_id.to_s.match?(/claude-(haiku|sonnet|opus|fable)-5/i)
    end

    def model_id_for(purpose)
      key = purpose.to_s
      if OPUS_46_PURPOSES.include?(key)
        opus_46_model_id
      elsif SONNET_46_PURPOSES.include?(key)
        sonnet_46_model_id
      elsif HAIKU_55_PURPOSES.include?(key)
        haiku_55_model_id
      elsif NOVA_LITE_PURPOSES.include?(key)
        nova_lite_model_id
      else
        raise ArgumentError, "No default model for purpose #{purpose.inspect}"
      end
    end

    def configured_model_id(purpose, env_key)
      ENV.fetch(env_key) { model_id_for(purpose) }
    end

    def opus_46_model_id
      "#{region_prefix}.#{OPUS_46_FOUNDATION_SUFFIX}"
    end

    def sonnet_46_model_id
      "#{region_prefix}.#{SONNET_46_FOUNDATION_SUFFIX}"
    end

    def haiku_55_model_id
      "#{region_prefix}.#{HAIKU_55_FOUNDATION_SUFFIX}"
    end

    def nova_lite_model_id
      "#{region_prefix}.#{NOVA_LITE_FOUNDATION_SUFFIX}"
    end

    def region_prefix
      region = RubyLLM.config.bedrock_region.presence || ENV["AWS_REGION"].presence || "us-east-1"
      if region.to_s.match?(/\Aus-gov-/i)
        "us-gov"
      else
        region.to_s.split("-").first.presence || "us"
      end
    end
  end
end
