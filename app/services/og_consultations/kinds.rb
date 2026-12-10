# frozen_string_literal: true

module OgConsultations
  # Central map of consultation kind → result class, job, runner, and display metadata.
  # Add new kinds here first, then wire controllers/jobs to look up via {.fetch}.
  #
  # Class names are stored as strings to avoid Zeitwerk circular loads at boot.
  module Kinds
    Entry = Data.define(
      :kind,
      :label,
      :result_class_name,
      :job_class_name,
      :runner_class_name,
      :llm_purpose,
      :billable
    ) do
      def result_class
        result_class_name.constantize
      end

      def job_class
        return nil if job_class_name.blank?

        job_class_name.constantize
      end

      def runner_class
        runner_class_name&.constantize
      end
    end

    REGISTRY = {
      OgConsultation::KIND_ABILITY_CLARITY => Entry.new(
        kind: OgConsultation::KIND_ABILITY_CLARITY,
        label: 'Ability clarity',
        result_class_name: 'AbilityClarityResult',
        job_class_name: 'AbilityClarityJob',
        runner_class_name: 'Maap::AbilityClarityRunner',
        llm_purpose: 'ability_clarity',
        billable: true
      ),
      OgConsultation::KIND_ASSIGNMENT_CLARITY => Entry.new(
        kind: OgConsultation::KIND_ASSIGNMENT_CLARITY,
        label: 'Assignment clarity',
        result_class_name: 'AssignmentClarityResult',
        job_class_name: 'AssignmentClarityJob',
        runner_class_name: 'Maap::AssignmentClarityRunner',
        llm_purpose: 'assignment_clarity',
        billable: true
      ),
      OgConsultation::KIND_POSITION_CLARITY => Entry.new(
        kind: OgConsultation::KIND_POSITION_CLARITY,
        label: 'Position clarity',
        result_class_name: 'PositionClarityResult',
        job_class_name: 'PositionClarityJob',
        runner_class_name: 'Maap::PositionClarityRunner',
        llm_purpose: 'position_clarity',
        billable: true
      ),
      OgConsultation::KIND_TEAMMATE_GROWTH => Entry.new(
        kind: OgConsultation::KIND_TEAMMATE_GROWTH,
        label: 'Teammate growth',
        result_class_name: 'TeammateGrowthResult',
        job_class_name: 'TeammateGrowthJob',
        runner_class_name: 'Maap::TeammateGrowthRunner',
        llm_purpose: 'teammate_growth',
        billable: true
      ),
      OgConsultation::KIND_POSITION_CHANGE_ELIGIBILITY => Entry.new(
        kind: OgConsultation::KIND_POSITION_CHANGE_ELIGIBILITY,
        label: 'Position-Change Eligibility',
        result_class_name: 'PositionChangeEligibilityResult',
        job_class_name: 'PositionChangeEligibilityJob',
        runner_class_name: 'Maap::PositionChangeEligibilityRunner',
        llm_purpose: 'position_change_eligibility',
        billable: true
      ),
      # Historical kind only — Meeting transcripts → FR path was retired (Phase 1).
      # Keep for Value Billing / Insights labels on existing og_consultations rows.
      OgConsultation::KIND_OGO_SEARCH_TRANSCRIPT => Entry.new(
        kind: OgConsultation::KIND_OGO_SEARCH_TRANSCRIPT,
        label: 'OGO search (transcript)',
        result_class_name: 'OgoSearchResult',
        job_class_name: nil,
        runner_class_name: nil,
        llm_purpose: 'transcript_chunk',
        billable: true
      ),
      OgConsultation::KIND_OGO_SEARCH_SLACK => Entry.new(
        kind: OgConsultation::KIND_OGO_SEARCH_SLACK,
        label: 'OGO search (Slack)',
        result_class_name: 'OgoSearchResult',
        job_class_name: 'PossibleObservationSlackSearchExtractionJob',
        runner_class_name: nil,
        llm_purpose: 'slack_chunk',
        billable: true
      ),
      OgConsultation::KIND_OGO_SEARCH_CONSULT => Entry.new(
        kind: OgConsultation::KIND_OGO_SEARCH_CONSULT,
        label: 'Consult OG to Find OGOs',
        result_class_name: 'OgoSearchResult',
        job_class_name: 'PossibleObservationConsultExtractionJob',
        runner_class_name: nil,
        llm_purpose: 'slack_chunk',
        billable: true
      ),
      # Ask OG: LLM invocations for cost ledger only — not Value Billing (like teammate_resolve).
      # Still uses an OgConsultation shell for job status / multi-turn threads.
      OgConsultation::KIND_ASK_OG => Entry.new(
        kind: OgConsultation::KIND_ASK_OG,
        label: 'Ask OG',
        result_class_name: 'AskOgResult',
        job_class_name: 'AskOgJob',
        runner_class_name: 'Assistant::AskOgRunner',
        llm_purpose: 'ask_og',
        billable: false
      ),
      OgConsultation::KIND_NO_RESULTS_ASK_OG_OFFER => Entry.new(
        kind: OgConsultation::KIND_NO_RESULTS_ASK_OG_OFFER,
        label: 'No Results Ask OG Offer',
        result_class_name: 'AskOgResult',
        job_class_name: 'AskOgJob',
        runner_class_name: 'Assistant::AskOgRunner',
        llm_purpose: 'no_results_ask_og_offer',
        billable: false
      ),
      # MAAP Suggestion (kind seat_suggestion): one billable consultation per conversation.
      # Replies reuse the same OgConsultation row; Value Billing counts the completed row once.
      # Focuses: Seat / Assignment / Abilities (Team deferred).
      OgConsultation::KIND_SEAT_SUGGESTION => Entry.new(
        kind: OgConsultation::KIND_SEAT_SUGGESTION,
        label: 'MAAP Suggestion',
        result_class_name: 'AskOgResult',
        job_class_name: 'AskOgJob',
        runner_class_name: 'Assistant::SeatSuggestionRunner',
        llm_purpose: 'seat_suggestion',
        billable: true
      ),
      OgConsultation::KIND_OGO_QUALITY => Entry.new(
        kind: OgConsultation::KIND_OGO_QUALITY,
        label: 'Consult OG about this OGO',
        result_class_name: 'OgoQualityResult',
        job_class_name: 'OgoQualityJob',
        runner_class_name: 'Observations::OgoQualityRunner',
        llm_purpose: 'ogo_quality',
        billable: true
      ),
      OgConsultation::KIND_CHECK_IN_PERIOD_BRIEF => Entry.new(
        kind: OgConsultation::KIND_CHECK_IN_PERIOD_BRIEF,
        label: 'Check-in period brief',
        result_class_name: 'CheckInPeriodBriefResult',
        job_class_name: 'CheckInPeriodBriefJob',
        runner_class_name: 'CheckIns::PeriodBriefRunner',
        llm_purpose: 'check_in_period_brief',
        billable: true
      ),
      OgConsultation::KIND_FEEDBACK_REQUEST_QUESTION_CLARITY => Entry.new(
        kind: OgConsultation::KIND_FEEDBACK_REQUEST_QUESTION_CLARITY,
        label: 'Feedback request question clarity',
        result_class_name: 'FeedbackRequestQuestionClarityResult',
        job_class_name: 'FeedbackRequestQuestionClarityJob',
        runner_class_name: 'FeedbackRequests::QuestionClarityRunner',
        llm_purpose: 'feedback_request_question_clarity',
        billable: true
      ),
      OgConsultation::KIND_PROTECT_FLOW_NUDGE => Entry.new(
        kind: OgConsultation::KIND_PROTECT_FLOW_NUDGE,
        label: 'Overall Health nudge',
        result_class_name: 'ProtectFlowNudgeResult',
        job_class_name: 'ProtectFlowNudgeConsultJob',
        runner_class_name: 'HealthNudges::NudgeConsultRunner',
        llm_purpose: 'protect_flow_nudge',
        billable: true
      ),
      OgConsultation::KIND_CHECK_INS_HEALTH_NUDGE => Entry.new(
        kind: OgConsultation::KIND_CHECK_INS_HEALTH_NUDGE,
        label: 'Check-ins Health nudge',
        result_class_name: 'ProtectFlowNudgeResult',
        job_class_name: 'ProtectFlowNudgeConsultJob',
        runner_class_name: 'HealthNudges::NudgeConsultRunner',
        llm_purpose: 'protect_flow_nudge',
        billable: true
      ),
      OgConsultation::KIND_GOALS_HEALTH_NUDGE => Entry.new(
        kind: OgConsultation::KIND_GOALS_HEALTH_NUDGE,
        label: 'Goals Health nudge',
        result_class_name: 'ProtectFlowNudgeResult',
        job_class_name: 'ProtectFlowNudgeConsultJob',
        runner_class_name: 'HealthNudges::NudgeConsultRunner',
        llm_purpose: 'protect_flow_nudge',
        billable: true
      ),
      OgConsultation::KIND_MILESTONES_HEALTH_NUDGE => Entry.new(
        kind: OgConsultation::KIND_MILESTONES_HEALTH_NUDGE,
        label: 'Milestones Health nudge',
        result_class_name: 'ProtectFlowNudgeResult',
        job_class_name: 'ProtectFlowNudgeConsultJob',
        runner_class_name: 'HealthNudges::NudgeConsultRunner',
        llm_purpose: 'protect_flow_nudge',
        billable: true
      ),
      OgConsultation::KIND_OBSERVATIONS_HEALTH_NUDGE => Entry.new(
        kind: OgConsultation::KIND_OBSERVATIONS_HEALTH_NUDGE,
        label: 'Observations Health nudge',
        result_class_name: 'ProtectFlowNudgeResult',
        job_class_name: 'ProtectFlowNudgeConsultJob',
        runner_class_name: 'HealthNudges::NudgeConsultRunner',
        llm_purpose: 'protect_flow_nudge',
        billable: true
      )
    }.freeze

    module_function

    def all
      REGISTRY.values
    end

    def kinds
      REGISTRY.keys
    end

    def fetch(kind)
      REGISTRY.fetch(kind.to_s)
    rescue KeyError
      raise KeyError, "Unknown OgConsultation kind: #{kind.inspect}. Register it in OgConsultations::Kinds."
    end

    def result_class_for(kind)
      fetch(kind).result_class
    end

    def job_class_for(kind)
      fetch(kind).job_class
    end

    def runner_class_for(kind)
      fetch(kind).runner_class
    end

    def label_for(kind)
      fetch(kind).label
    end

    def known?(kind)
      REGISTRY.key?(kind.to_s)
    end
  end
end
