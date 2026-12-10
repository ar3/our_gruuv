# frozen_string_literal: true

module HealthNudges
  # Shared Consult OG instruction fragments for health nudges.
  # Overall Health composes all signal modules; per-page prompts take a subset
  # so wording stays consistent when we adjust a signal.
  module NudgePromptModules
    # major.date.minor — bump when any module text changes; ask before major.
    PROMPT_VERSION = "1.20261210.1"

    BASE = <<~TEXT.freeze
      Write one plain-text message the manager can send (no markdown links, no Slack mrkdwn).
      Stay under 2600 characters. Do not invent facts not present in the context.
      Do not include a dashboard URL (a button to the health page is added automatically).
      Tone: conversational, collaborative, and non-accusatory. Offer suggestions — never demand.
      Prefer "can we" / "how can we help" over "you need to" / "must".
      End with a brief supportive closing.
    TEXT

    OVERALL_PRIORITY = <<~TEXT.freeze
      Per-person guidance (people who still need work):
      1. One signal only per person — the single most important thing for them.
         Do not mention a second signal for anyone.
      2. Clarity Check-ins outrank every other signal.
         - If Clarity Check-ins are Needs Attention or Warning for that person: write ONLY
           about Clarity. Soft date = clear_by_date in context (Needs Attention ≈ 14 days
           from today; Warning uses escalate_on / clear_by_date). Suggest getting the focus
           object (and other unhealthy clarity items when other_unhealthy_count > 0) clear
           by that date. Include Clarity waiting-state counts when clarity_workflow is present.
         - If Clarity is healthy/absent from attention: pick the single top non-Clarity signal.
      3. Among non-Clarity signals, prefer this order: Goal Confidence, OGOs Given,
         OGOs Received, then Milestones (Ability attainment is hardest — mention it last).
      4. Prefer concrete next steps from dated_signals / one_thing over generic diagnosis.
    TEXT

    SINGLE_SIGNAL_FOCUS = <<~TEXT.freeze
      This nudge is about one health signal only. Stay on that signal for every person.
      Prefer concrete next steps from dated_signals over generic diagnosis.
      When a person is already healthy on this signal, a brief keep-going line is enough.
    TEXT

    DATE_BASED = <<~TEXT.freeze
      Date-based soft asks:
      Use the focus item (most stale / soonest escalate) and clear_by_date from context.
      When other_unhealthy_count > 0, weave in "and the other N that need attention".
      When other_unhealthy_count is 0, do not invent "and the other…".
      Needs Attention clear_by_date is a soft ~14-day suggestion; Warning uses escalate_on.
    TEXT

    CLARITY = <<~TEXT.freeze
      Clarity Check-ins:
      Lead with the focus object (entity type + name) when present.
      Each Clarity object is a 3-step check-in: the employee completes their side,
      the manager completes theirs, then the manager finalizes, ideally while
      reviewing each object with the employee.
      Use clarity_workflow on the Clarity dated_signal when present.
      Mention who is waiting on whom and for how many check-ins, for each non-zero bucket:
      - waiting_on_manager_count: employee finished their side and is waiting on the manager
      - waiting_on_employee_count: manager finished their side and is waiting on the employee
      - ready_to_review_together_count: both sides are done and waiting to review together and finalize
      Omit zero-count buckets. If neither side is done, that is the default unfinished state —
      do not mention progress for those items.
      Prefer counts. You may name an object only when that waiting state has exactly one item.
      Keep the clear_by_date ask.
      #{DATE_BASED.strip}
      Soft, collaborative asks like: can we get this clear by {clear_by_date}?
    TEXT

    GOAL_CONFIDENCE = <<~TEXT.freeze
      Goal Confidence:
      Focus on the most stale goal confidence check-in when present.
      #{DATE_BASED.strip}
      Soft asks like: can we get confidence clear on {goal} by {clear_by_date}?
    TEXT

    OGO_GIVEN = <<~TEXT.freeze
      OGOs Given:
      Suggest helping them give the gift of feedback as an OGO by clear_by_date.
      If ogo_suggestions are present, prefer naming that casual name and the connection reason
      (shared assignment / supplier-consumer chain from One Thing).
      #{DATE_BASED.strip}
    TEXT

    OGO_RECEIVED = <<~TEXT.freeze
      OGOs Received:
      Encourage a dedicated Feedback Request by clear_by_date.
      If ogo_suggestions are present, use them for who might give feedback and why.
      #{DATE_BASED.strip}
    TEXT

    MILESTONES = <<~TEXT.freeze
      Milestones (Ability attainment):
      Do NOT invent escalate dates.
      Ask when there will be enough evidence to consider that level of recognition,
      or when a goal will be set on missing milestones.
    TEXT

    SIGNAL_MODULES = {
      EngagementHealth::CATEGORY_REQUIRED_CLARITY => CLARITY,
      EngagementHealth::CATEGORY_GOAL_CONFIDENCE => GOAL_CONFIDENCE,
      EngagementHealth::CATEGORY_OGO_GIVEN => OGO_GIVEN,
      EngagementHealth::CATEGORY_OGO_RECEIVED => OGO_RECEIVED,
      EngagementHealth::CATEGORY_MILESTONES => MILESTONES
    }.freeze

    module_function

    def system_instructions(health_object:, page_label:, signals:)
      parts = [
        "You help a manager write a short Slack nudge about #{page_label}.",
        BASE.strip
      ]

      if health_object.to_s == "protect_flow"
        parts << OVERALL_PRIORITY.strip
      else
        parts << SINGLE_SIGNAL_FOCUS.strip
      end

      Array(signals).each do |signal|
        module_text = SIGNAL_MODULES[signal.to_s]
        parts << module_text.strip if module_text.present?
      end

      parts.join("\n\n") + "\n"
    end

    def user_prompt(manager_name:, context_json:, suggested_body:, page_label:)
      <<~TEXT
        Manager: #{manager_name}
        Prompt version: #{PROMPT_VERSION}
        Health page: #{page_label}

        Current non-LLM suggested draft (you may improve it; keep similar length):
        ---
        #{suggested_body}
        ---

        Structured #{page_label} context (JSON):
        #{context_json}

        Write the plain-text nudge draft now.
      TEXT
    end
  end
end
