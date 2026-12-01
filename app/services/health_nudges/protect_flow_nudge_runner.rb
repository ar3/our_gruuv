# frozen_string_literal: true

module HealthNudges
  # Back-compat alias — job still references this constant.
  class ProtectFlowNudgeRunner
    def self.call(og_consultation:)
      NudgeConsultRunner.call(og_consultation: og_consultation)
    end
  end
end
