# frozen_string_literal: true

module HealthNudges
  # Composes per-health-object Consult OG prompts from shared signal modules.
  module NudgePrompts
    PROMPT_VERSION = NudgePromptModules::PROMPT_VERSION

    module_function

    def system_instructions(health_object)
      config = Registry.fetch(health_object)
      NudgePromptModules.system_instructions(
        health_object: health_object,
        page_label: config.fetch(:label),
        signals: config.fetch(:signals)
      )
    end

    def user_prompt(health_object:, manager_name:, context_json:, suggested_body:)
      config = Registry.fetch(health_object)
      NudgePromptModules.user_prompt(
        manager_name: manager_name,
        context_json: context_json,
        suggested_body: suggested_body,
        page_label: config.fetch(:label)
      )
    end
  end
end
