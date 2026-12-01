# frozen_string_literal: true

module HealthNudges
  # Back-compat wrapper for Overall Health Consult OG.
  class StartProtectFlowNudgeConsult
    def self.call(**kwargs)
      StartNudgeConsult.call(**kwargs, health_object: "protect_flow")
    end
  end
end
