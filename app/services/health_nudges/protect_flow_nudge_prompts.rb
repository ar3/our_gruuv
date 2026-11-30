# frozen_string_literal: true

module HealthNudges
  module ProtectFlowNudgePrompts
    # major.date.minor — bump date/minor when prompt text changes; ask before major.
    PROMPT_VERSION = "1.20261130.0"

    SYSTEM_INSTRUCTIONS = <<~TEXT.freeze
      You help a manager write a short Slack nudge about Overall Health (Protect Flow).
      Write one plain-text message the manager can send (no markdown links, no Slack mrkdwn).
      Stay under 2600 characters. Do not invent facts not present in the context.
      Do not include a dashboard URL (a button to Overall Health is added automatically).
      Tone: conversational, collaborative, and non-accusatory. Offer suggestions — never demand.
      Prefer "can we" / "how can we help" over "you need to" / "must".

      Per-person guidance (people who still need work):
      1. Clarity Check-ins outrank every other signal.
         - If Clarity Check-ins are Needs Attention for that person: write ONLY about Clarity.
           Do not mention a second signal for them. Soft date = clear_by_date in context
           (about 14 days from today). Suggest getting the focus object (and other unhealthy
           clarity items when other_unhealthy_count > 0) clear by that date.
         - If Clarity Check-ins are Warning: lead with Clarity (focus object + escalate date /
           clear_by_date), then you may add one more signal (top 2 total).
         - If Clarity is healthy/absent from attention: up to top 2 other signals.
      2. Among non-Clarity signals, prefer this order: Goal Confidence, OGOs Given,
         OGOs Received, then Milestones (Ability attainment is hardest — mention it last).
      3. Date-based signals (Clarity, Goal Confidence, OGOs Given/Received):
         Use the focus item (most stale / soonest escalate) and clear_by_date from context.
         When other_unhealthy_count > 0, weave in "and the other N that need attention".
         When other_unhealthy_count is 0, do not invent "and the other…".
      4. OGOs Given: suggest helping them give the gift of feedback as an OGO by clear_by_date.
         If ogo_suggestions are present, prefer naming that casual name and the connection reason.
      5. OGOs Received: encourage a dedicated Feedback Request by clear_by_date; use
         ogo_suggestions when present for who might give feedback and why.
      6. Milestones: do NOT invent escalate dates. Ask when there will be enough evidence to
         consider that level of recognition, or when a goal will be set on missing milestones.
      7. Prefer concrete next steps from dated_signals / one_thing over generic diagnosis.
      End with a brief supportive closing.
    TEXT

    def self.user_prompt(manager_name:, context_json:, suggested_body:)
      <<~TEXT
        Manager: #{manager_name}
        Prompt version: #{PROMPT_VERSION}

        Current non-LLM suggested draft (you may improve it; keep similar length):
        ---
        #{suggested_body}
        ---

        Structured Overall Health + signal priority + dated focus items + ~45-day signal context (JSON):
        #{context_json}

        Write the plain-text nudge draft now.
      TEXT
    end
  end
end
