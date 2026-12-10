# frozen_string_literal: true

module HealthNudges
  # Counts in-progress Clarity check-in sides for Needs Attention / Warning items.
  # Three-step flow: employee side, manager side, then joint review/finalize.
  class ClarityWaitingState
    COUNTED_STATUSES = [
      EngagementHealth::WARNING,
      EngagementHealth::NEEDS_ATTENTION
    ].freeze

    EMPTY = {
      waiting_on_manager_count: 0,
      waiting_on_manager_names: [],
      waiting_on_employee_count: 0,
      waiting_on_employee_names: [],
      ready_to_review_together_count: 0,
      ready_to_review_together_names: [],
      neither_side_done_count: 0
    }.freeze

    def self.by_teammate_id(organization:, teammate_ids:)
      ids = Array(teammate_ids).compact
      return {} if ids.empty? || organization.blank?

      items = EngagementHealthStatus
        .items
        .where(
          organization: organization,
          teammate_id: ids,
          category: EngagementHealth::CATEGORY_REQUIRED_CLARITY
        )
      items.group_by(&:teammate_id).transform_values { |rows| for_items(rows) }
    end

    def self.for_items(items)
      state = EMPTY.transform_values { |value| value.is_a?(Array) ? [] : 0 }

      Array(items).each do |item|
        next unless counted_item?(item)

        inputs = item_inputs(item)
        name = inputs["name"].to_s.presence
        employee_done = truthy?(inputs["open_employee_completed"])
        manager_done = truthy?(inputs["open_manager_completed"])

        if employee_done && manager_done
          state[:ready_to_review_together_count] += 1
          state[:ready_to_review_together_names] << name if name
        elsif employee_done
          state[:waiting_on_manager_count] += 1
          state[:waiting_on_manager_names] << name if name
        elsif manager_done
          state[:waiting_on_employee_count] += 1
          state[:waiting_on_employee_names] << name if name
        else
          state[:neither_side_done_count] += 1
        end
      end

      state
    end

    def self.suggested_clause(state, employee_name:)
      return nil if state.blank?

      parts = []
      manager_count = state[:waiting_on_manager_count].to_i
      employee_count = state[:waiting_on_employee_count].to_i
      review_count = state[:ready_to_review_together_count].to_i
      parts << "#{manager_count} waiting on you" if manager_count.positive?
      if employee_count.positive?
        who = employee_name.presence || "them"
        parts << "#{employee_count} waiting on #{who}"
      end
      parts << "#{review_count} ready to review together" if review_count.positive?
      parts.presence&.join(", ")
    end

    def self.consult_payload(state)
      payload = (state.presence || EMPTY).dup
      payload[:three_step] =
        "Each Clarity object is a 3-step check-in: the employee completes their side, " \
        "the manager completes theirs, then the manager finalizes, ideally while reviewing " \
        "each object with the employee."
      payload
    end

    def self.counted_item?(item)
      status = item.respond_to?(:status) ? item.status : item[:status]
      COUNTED_STATUSES.include?(status.to_s)
    end
    private_class_method :counted_item?

    def self.item_inputs(item)
      raw = item.respond_to?(:inputs) ? item.inputs : {}
      raw.is_a?(Hash) ? raw.stringify_keys : {}
    end
    private_class_method :item_inputs

    def self.truthy?(value)
      value == true || value.to_s == "true"
    end
    private_class_method :truthy?
  end
end
