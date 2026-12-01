# frozen_string_literal: true

module Organizations
  class HealthNudgeConsultsController < Organizations::OrganizationNamespaceBaseController
    include Organizations::ProtectFlowTeammateFiltering
    include Organizations::HealthNudgeActions

    before_action :require_authentication
    before_action :set_health_object!

    def create
      authorize_health_page!
      manager = resolve_health_nudge_manager_teammate
      unless manager
        return redirect_back_to_health(alert: "Select a specific manager to Consult OG.")
      end

      if restore_requested?
        HealthNudges::DraftStore.for(
          person: current_person,
          organization: @organization,
          manager_teammate: manager,
          health_object: @health_object
        ).restore_consultation!
        return redirect_back_to_health(notice: "Restored today’s Consult OG draft.")
      end

      if restore_suggested_requested?
        people, stats = load_people_and_stats_for!
        draft = HealthNudges::DraftStore.for(
          person: current_person,
          organization: @organization,
          manager_teammate: manager,
          health_object: @health_object
        )
        message = HealthNudges::Message.new(
          health_object: @health_object,
          organization: @organization,
          manager_teammate: manager,
          spotlight_stats: stats,
          employee_count: people.size
        )
        suggested = HealthNudges::SuggestedBody.call(message: message, people: people)
        draft.ensure_suggested!(suggested)
        draft.restore_suggested!
        return redirect_back_to_health(notice: "Restored suggested nudge draft.")
      end

      people, stats = load_people_and_stats_for!
      result = HealthNudges::StartNudgeConsult.call(
        organization: @organization,
        manager_teammate: manager,
        nudger_teammate: current_company_teammate,
        people: people,
        spotlight_stats: stats,
        health_object: @health_object
      )

      if result.ok?
        redirect_back_to_health(notice: "Consult OG started. This panel will update when processing finishes.")
      else
        redirect_back_to_health(alert: result.error)
      end
    end

    def status
      authorize_health_page!
      manager = resolve_health_nudge_manager_teammate
      kind = HealthNudges::Registry.fetch(@health_object).fetch(:consult_kind)
      run =
        if manager
          OgConsultation
            .where(
              kind: kind,
              subject: manager,
              organization: @organization,
              triggered_by_teammate: current_company_teammate
            )
            .where("created_at >= ?", Time.zone.now.beginning_of_day)
            .latest_first
            .first
        end

      if run.nil?
        return render json: { status: "none", id: nil, elapsed_seconds: 0, stale: false, slow: false }
      end

      render json: OgConsultations::StatusPayload.for_consultation(run, error_message: run.error_message)
    end

    private

    def require_authentication
      return if current_person

      redirect_unauthenticated_to_login!(message: "Please log in.", flash_key: :alert)
    end

    def set_health_object!
      @health_object = params[:health_object].to_s
      return if HealthNudges::Registry.valid?(@health_object)

      redirect_to organization_path(@organization), alert: "Unknown health page."
    end

    def authorize_health_page!
      policy_method =
        case @health_object
        when "protect_flow" then :protect_flow?
        when "goals_health" then :goals_health?
        when "check_ins_health" then :check_ins_health?
        when "milestones_health" then :milestones_health?
        when "observations_health" then :observations_health?
        else :show?
        end
      authorize @organization, policy_method
    end

    def health_nudge_manager_filter_viewable?(manager_id)
      case @health_object
      when "protect_flow"
        protect_flow_manager_viewable?(manager_id)
      when "goals_health", "check_ins_health", "milestones_health", "observations_health"
        spotlight_service_for(@health_object).manager_filter_viewable?(manager_id)
      else
        false
      end
    end

    def load_people_and_stats_for!
      case @health_object
      when "protect_flow"
        teammates = filtered_teammates_for_protect_flow.to_a
        store = ProtectFlow::WeekSnapshotStore.for(person: current_person, organization: @organization)
        plan = ProtectFlow::PlanBuilder.call(
          organization: @organization,
          week_store: store,
          teammates: teammates,
          week_start: params[:week_start].presence,
          viewer: current_company_teammate
        )
        [plan[:people], HealthNudges::Service.spotlight_stats_from_protect_flow_plan(plan)]
      when "goals_health"
        load_from_spotlight!(:from_goals_rows)
      when "check_ins_health"
        load_from_spotlight!(:from_check_ins_rows)
      when "milestones_health"
        load_from_spotlight!(:from_milestones_rows)
      when "observations_health"
        load_from_spotlight!(:from_observations_rows)
      else
        [[], {}]
      end
    end

    def load_from_spotlight!(entries_method)
      service = spotlight_service_for(@health_object)
      data = service.rows_and_spotlight_for(params[:manager_id])
      entries = HealthNudges::EmployeeEntries.public_send(entries_method, data[:rows])
      people = HealthNudges::PeopleFromEntries.call(entries: entries, health_object: @health_object)
      [people, data[:spotlight_stats]]
    end

    def spotlight_service_for(health_object)
      klass =
        case health_object
        when "goals_health" then GoalsHealthSpotlightService
        when "check_ins_health" then CheckInsHealthSpotlightService
        when "milestones_health" then MilestonesHealthSpotlightService
        when "observations_health" then ObservationsHealthSpotlightService
        else
          raise ArgumentError, "No spotlight service for #{health_object}"
        end
      klass.new(
        organization: @organization,
        current_person: current_person,
        current_company_teammate: current_company_teammate,
        manage_employment: policy(@organization).manage_employment?
      )
    end

    def restore_requested?
      params[:restore_consultation].present? || params[:intent].to_s == "restore_consultation"
    end

    def restore_suggested_requested?
      params[:restore_suggested].present? || params[:intent].to_s == "restore_suggested"
    end

    def redirect_back_to_health(notice: nil, alert: nil)
      path_name =
        case @health_object
        when "protect_flow" then :organization_protect_flow_path
        when "goals_health" then :organization_goals_health_path
        when "check_ins_health" then :organization_check_ins_health_path
        when "milestones_health" then :organization_milestones_health_path
        when "observations_health" then :organization_observations_health_path
        else :organization_path
        end
      opts = { manager_id: params[:manager_id], nudge: 1 }.compact
      opts[:week_start] = params[:week_start] if params[:week_start].present?
      redirect_to(
        public_send(path_name, @organization, **opts, anchor: "healthNudge-#{@health_object}"),
        notice: notice,
        alert: alert
      )
    end
  end
end
