# frozen_string_literal: true

module HealthNudges
  # Back-compat wrapper — Overall Health uses the shared nudge prompt modules.
  module ProtectFlowNudgePrompts
    PROMPT_VERSION = NudgePrompts::PROMPT_VERSION

    def self.SYSTEM_INSTRUCTIONS
      NudgePrompts.system_instructions("protect_flow")
    end

    def self.user_prompt(manager_name:, context_json:, suggested_body:)
      NudgePrompts.user_prompt(
        health_object: "protect_flow",
        manager_name: manager_name,
        context_json: context_json,
        suggested_body: suggested_body
      )
    end
  end
end
