# frozen_string_literal: true

module Organizations
  # Back-compat: Overall Health Consult OG routes into the shared controller.
  class ProtectFlowNudgeConsultsController < HealthNudgeConsultsController
    private

    def set_health_object!
      params[:health_object] = "protect_flow"
      @health_object = "protect_flow"
    end
  end
end
