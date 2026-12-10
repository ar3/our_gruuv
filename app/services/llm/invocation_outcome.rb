# frozen_string_literal: true

module Llm
  # Records review and usage outcomes that the product already learns after a call.
  class InvocationOutcome
    def self.record_usage_for_consultation(consultation, usage_outcome)
      return if consultation.blank? || usage_outcome.blank?

      consultation.llm_invocations.update_all(
        usage_outcome: usage_outcome,
        outcome_recorded_at: Time.current,
        updated_at: Time.current
      )
    end

    def self.record_confirmed_for_consultation(consultation)
      return if consultation.blank?

      consultation.llm_invocations.update_all(
        outcome: "confirmed",
        outcome_recorded_at: Time.current,
        updated_at: Time.current
      )
    end

    def self.sync_consult_review(consult)
      return if consult.blank?

      consultation = OgConsultation.latest_for(
        subject: consult,
        kind: OgConsultation::KIND_OGO_SEARCH_CONSULT
      )
      sync_item_counts(consultation, consult.extraction_items)
    end

    def self.sync_slack_batch_review(batch)
      return if batch.blank?

      consultation = OgConsultation.latest_for(
        subject: batch,
        kind: OgConsultation::KIND_OGO_SEARCH_SLACK
      )
      sync_item_counts(consultation, batch.extraction_items)
    end

    def self.record_slack_moment(moment, outcome)
      return if moment.blank? || outcome.blank?

      batch = moment.possible_observation_slack_search_batch
      return if batch.blank?

      consultation = OgConsultation.latest_for(
        subject: batch,
        kind: OgConsultation::KIND_OGO_SEARCH_SLACK
      )
      return if consultation.blank?

      attrs = {
        outcome: outcome,
        outcome_recorded_at: Time.current,
        updated_at: Time.current
      }
      consultation.llm_invocations.where(purpose: "slack_chunk").find_each do |invocation|
        counts = {}
        if outcome == "promoted"
          counts[:accuracy_promoted_count] = invocation.accuracy_promoted_count.to_i + 1
        elsif outcome == "dismissed"
          counts[:accuracy_dismissed_count] = invocation.accuracy_dismissed_count.to_i + 1
        end
        invocation.update_columns(attrs.merge(counts))
      end
    end

    def self.sync_item_counts(consultation, items)
      return if consultation.blank?

      rows = Array(items)
      promoted = rows.count { |item| item_value(item, :observation_id).present? }
      dismissed = rows.count { |item| item_value(item, :dismissed_at).present? }
      outcome =
        if promoted.positive?
          "promoted"
        elsif dismissed.positive?
          "dismissed"
        else
          "completed"
        end

      consultation.llm_invocations.where(purpose: %w[transcript_cue_ratings slack_chunk]).update_all(
        accuracy_promoted_count: promoted,
        accuracy_dismissed_count: dismissed,
        outcome: outcome,
        outcome_recorded_at: Time.current,
        updated_at: Time.current
      )
    end

    def self.item_value(item, key)
      return item[key] || item[key.to_s] if item.respond_to?(:[])

      nil
    end
    private_class_method :item_value
  end
end
