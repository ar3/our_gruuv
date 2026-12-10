# frozen_string_literal: true

module HealthNudges
  class NudgeConsultRunner
    def self.call(og_consultation:)
      new(og_consultation: og_consultation).call
    end

    def initialize(og_consultation:)
      @consultation = og_consultation
      @result = og_consultation.result
      @result = ProtectFlowNudgeResult.find_by(og_consultation_id: og_consultation.id) if @result.blank?
    end

    def call
      unless bedrock_configured?
        fail_consultation("AWS Bedrock is not configured (missing access key, secret, or region).")
        return false
      end

      payload = (@result&.payload || {}).stringify_keys
      health_object = payload["health_object"].presence ||
                      Registry.health_object_for_consult_kind(@consultation.kind) ||
                      "protect_flow"
      manager = @consultation.subject
      organization = @consultation.organization
      suggested = payload["suggested_body"].to_s
      people_ids = Array(payload["people_teammate_ids"]).map(&:to_i)
      teammates = CompanyTeammate.where(id: people_ids).includes(:person)

      people, context =
        if health_object == "protect_flow"
          protect_flow_people_and_context(organization, teammates)
        else
          signal_people_and_context(organization, teammates, health_object, payload)
        end

      context_json = JSON.pretty_generate(context).truncate(24_000)
      model_id = Llm::PurposeDefaults.configured_model_id("protect_flow_nudge", "PROTECT_FLOW_NUDGE_BEDROCK_MODEL_ID")
      purpose = OgConsultations::Kinds.fetch(@consultation.kind).llm_purpose
      llm = Llm::Client.call(
        purpose: purpose,
        model_id: model_id,
        system_instructions: NudgePrompts.system_instructions(health_object),
        user_prompt: NudgePrompts.user_prompt(
          health_object: health_object,
          manager_name: manager.person&.casual_name || "Manager",
          context_json: context_json,
          suggested_body: suggested
        ),
        organization_id: @consultation.organization_id,
        triggered_by_teammate_id: @consultation.triggered_by_teammate_id,
        parent: @consultation,
        prompt_version: NudgePrompts::PROMPT_VERSION
      )

      draft_body = llm.content.to_s.strip
      draft_body = suggested if draft_body.blank?
      draft_body = draft_body.truncate(SuggestedBody::MAX_CHARS)

      @result.update!(
        output_text: draft_body,
        payload: payload.merge("draft_body" => draft_body, "health_object" => health_object)
      )
      @consultation.update!(
        status: "completed",
        completed_at: Time.current,
        units_completed: 1,
        result: @result
      )

      DraftStore.for(
        person: @consultation.triggered_by_teammate.person,
        organization: organization,
        manager_teammate: manager,
        health_object: health_object
      ).record_consultation!(consultation_id: @consultation.id, og_consulted_body: draft_body)

      true
    rescue StandardError => e
      fail_consultation(e.message)
      false
    end

    private

    def protect_flow_people_and_context(organization, teammates)
      store = ProtectFlow::WeekSnapshotStore.for(
        person: @consultation.triggered_by_teammate.person,
        organization: organization
      )
      plan = ProtectFlow::PlanBuilder.call(
        organization: organization,
        week_store: store,
        teammates: teammates.to_a,
        viewer: @consultation.triggered_by_teammate
      )
      people = plan[:people]
      context = ProtectFlowNudgeContextBuilder.call(
        organization: organization,
        people: people,
        viewer: @consultation.triggered_by_teammate
      )
      [people, context]
    end

    def signal_people_and_context(organization, teammates, health_object, payload)
      # Prefer people rebuilt from ids; fall back to suggested-only empty attention.
      people = teammates.map do |tm|
        {
          teammate: tm,
          teammate_id: tm.id,
          name: tm.person&.casual_name || "Teammate",
          worst_status: EngagementHealth::WARNING,
          attention_items: [
            {
              category: Array(Registry.fetch(health_object)[:signals]).first,
              status: EngagementHealth::WARNING,
              short_title: Registry.fetch(health_object)[:short_title]
            }
          ]
        }
      end

      # Enrich worst_status from EH category rollups when present.
      rollups = EngagementHealthStatus
        .where(organization: organization, teammate_id: teammates.map(&:id), level: "category")
        .where(category: Registry.fetch(health_object)[:signals])
      by_tm = rollups.group_by(&:teammate_id)
      people = people.map do |person|
        rows = Array(by_tm[person[:teammate_id]])
        next person if rows.empty?

        worst = EngagementHealth.worst_status(rows.map(&:status))
        attention = rows.reject { |r| r.status == EngagementHealth::HEALTHY }.map do |r|
          {
            category: r.category,
            status: r.status,
            short_title: ProtectFlow::PlanBuilder::CATEGORY_SHORT_LABELS[r.category] || r.category.humanize
          }
        end
        person.merge(worst_status: worst, attention_items: attention)
      end

      context = SignalContextBuilder.call(
        organization: organization,
        people: people,
        health_object: health_object,
        viewer: @consultation.triggered_by_teammate
      )
      [people, context]
    end

    def bedrock_configured?
      ENV["AWS_ACCESS_KEY_ID"].present? && ENV["AWS_SECRET_ACCESS_KEY"].present? && ENV["AWS_REGION"].present?
    end

    def fail_consultation(message)
      @consultation.update!(
        status: "failed",
        completed_at: Time.current,
        error_message: message.to_s.truncate(500)
      )
    end
  end
end
