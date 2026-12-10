# frozen_string_literal: true

module Assistant
  # Continues a no-results offer as a normal Ask OG conversation.
  class ContinueAskOgOffer
    def self.call(...) = new(...).call

    def initialize(og_consultation:)
      @consultation = og_consultation
    end

    def call
      return Result.err("Ask OG offer missing") unless @consultation.kind == OgConsultation::KIND_NO_RESULTS_ASK_OG_OFFER
      return Result.err("Ask OG is still thinking") if @consultation.in_flight?

      @consultation.update!(kind: OgConsultation::KIND_ASK_OG)
      Result.ok(consultation: @consultation, result: @consultation.result)
    end
  end
end
