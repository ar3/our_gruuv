# frozen_string_literal: true

module HealthNudges
  # Compact dated-signal context for single-signal (or multi-signal) health nudges.
  # Overall Health still uses ProtectFlowNudgeContextBuilder for richer One Thing context.
  class SignalContextBuilder
    SOFT_CLEAR_DAYS_WHEN_NEEDS_ATTENTION = 14
    DATE_FORMAT = "%b %-d, %Y"

    def self.call(organization:, people:, health_object:, viewer: nil)
      new(organization: organization, people: people, health_object: health_object, viewer: viewer).call
    end

    def initialize(organization:, people:, health_object:, viewer: nil)
      @organization = organization
      @people = Array(people)
      @health_object = health_object.to_s
      @viewer = viewer
      @config = Registry.fetch(@health_object)
      @reference_date = Date.current
      @signals = Array(@config[:signals])
    end

    def call
      items_by_key = load_items_by_teammate_category
      {
        health_object: @health_object,
        page_label: @config[:label],
        signal_priority_order: @signals,
        people: @people.map { |person| person_payload(person, items_by_key) }
      }
    end

    private

    def person_payload(person, items_by_key)
      teammate = person[:teammate]
      one_thing = one_thing_attention_for(teammate)
      {
        name: person[:name],
        teammate_id: person[:teammate_id],
        worst_status: person[:worst_status],
        attention: Array(person[:attention_items]).map { |a|
          { category: a[:category], status: a[:status], short_title: a[:short_title] }
        },
        dated_signals: dated_signals_for(person, items_by_key, one_thing)
      }
    end

    def dated_signals_for(person, items_by_key, one_thing)
      categories =
        if Array(person[:attention_items]).any?
          Array(person[:attention_items]).map { |a| a[:category].to_s }
        else
          @signals
        end

      categories.uniq.filter_map do |category|
        next if category == "pending_health"
        next unless @signals.map(&:to_s).include?(category)

        items = Array(items_by_key[[person[:teammate_id], category]])
          .reject { |row| row.status == EngagementHealth::HEALTHY }
        status = items.map(&:status).then { |statuses|
          EngagementHealth.worst_status(statuses)
        }
        next if status == EngagementHealth::HEALTHY && items.empty?

        # If category rollup is unhealthy but items missing, still emit a row.
        effective_status = if items.any?
                             status
                           else
                             person[:worst_status].presence || EngagementHealth::WARNING
                           end
        next if effective_status == EngagementHealth::HEALTHY

        focus = most_stale_item(category, items)
        other_count = [items.size - 1, 0].max
        escalate_on = focus && escalate_date_for(category, item_inputs(focus))
        clear_by = clear_by_date(status: effective_status, escalate_on: escalate_on)

        payload = {
          category: category,
          short_title: ProtectFlow::PlanBuilder::CATEGORY_SHORT_LABELS[category] || category.humanize,
          status: effective_status,
          date_based: category != EngagementHealth::CATEGORY_MILESTONES,
          other_unhealthy_count: [other_count, 0].max,
          escalate_on: escalate_on&.strftime(DATE_FORMAT),
          clear_by_date: clear_by&.strftime(DATE_FORMAT),
          focus: focus && {
            entity_type: focus.entity_type,
            name: item_inputs(focus)["name"],
            last_event_on: parse_date(item_inputs(focus)["last_event_at"])&.strftime(DATE_FORMAT)
          }
        }

        if category.in?([EngagementHealth::CATEGORY_OGO_GIVEN, EngagementHealth::CATEGORY_OGO_RECEIVED])
          payload[:ogo_suggestions] = ogo_suggestions_for(category, one_thing)
        end

        if category == EngagementHealth::CATEGORY_MILESTONES
          payload[:milestone_guidance] =
            "Ask when there will be enough evidence for recognition, or when a goal will be set " \
            "on missing milestones — do not invent an escalate date."
          payload[:unhealthy_names] = items.filter_map { |row| item_inputs(row)["name"].presence }.first(5)
        end

        if category == EngagementHealth::CATEGORY_REQUIRED_CLARITY
          payload[:clarity_workflow] = ClarityWaitingState.consult_payload(
            ClarityWaitingState.for_items(items)
          )
        end

        payload
      end
    end

    def most_stale_item(category, items)
      items.min_by do |item|
        escalate = escalate_date_for(category, item_inputs(item)) || Date.new(1, 1, 1)
        [
          escalate,
          EngagementHealth.status_severity_rank(item.status),
          item_inputs(item)["name"].to_s.downcase
        ]
      end
    end

    def clear_by_date(status:, escalate_on:)
      if status.to_s == EngagementHealth::NEEDS_ATTENTION
        @reference_date + SOFT_CLEAR_DAYS_WHEN_NEEDS_ATTENTION.days
      else
        escalate_on
      end
    end

    def escalate_date_for(category, inputs)
      case category
      when EngagementHealth::CATEGORY_REQUIRED_CLARITY
        parse_date(inputs["needs_attention_at"])
      when EngagementHealth::CATEGORY_GOAL_CONFIDENCE,
           EngagementHealth::CATEGORY_OGO_GIVEN,
           EngagementHealth::CATEGORY_OGO_RECEIVED
        last_event = parse_date(inputs["last_event_at"])
        needs_at = positive_int(inputs["needs_attention_at_days"])
        return @reference_date if last_event.blank?
        return nil if needs_at.blank?

        last_event + needs_at.days
      end
    end

    def ogo_suggestions_for(category, one_thing)
      key =
        if category == EngagementHealth::CATEGORY_OGO_GIVEN
          "no_observation_given_30d"
        else
          "no_observation_received_30d"
        end
      row = one_thing.find { |r| r[:key] == key }
      Array(row&.dig(:ogo_suggestions)).first(3)
    end

    def one_thing_attention_for(teammate)
      return [] unless teammate
      ogo_signals = [EngagementHealth::CATEGORY_OGO_GIVEN, EngagementHealth::CATEGORY_OGO_RECEIVED]
      return [] if (@signals.map(&:to_s) & ogo_signals).empty?

      link = teammate.one_on_one_link || OneOnOneLink.new(teammate: teammate)
      carousel = OneOnOne::PriorityCarouselBuilder.call(
        organization: @organization,
        teammate: teammate,
        one_on_one_link: link,
        viewing_company_teammate: @viewer
      )
      order = ProtectFlowNudgeContextBuilder::ONE_THING_PRIORITY_ORDER
      Array(carousel[:priorities]).each_with_index.filter_map do |row, idx|
        next unless row[:needs_attention] && !row[:not_applicable]

        position = row[:position] || (idx + 1)
        key = order.find { |o| o[:position] == position }&.dig(:key)
        next unless key.in?(%w[no_observation_given_30d no_observation_received_30d])

        {
          key: key,
          ogo_suggestions: Array(row[:items]).filter_map { |item|
            next unless item.is_a?(Hash)

            {
              other_casual_name: item[:other_teammate]&.person&.casual_name,
              reason: item[:text].to_s.truncate(220),
              scenario: item[:scenario]
            }
          }.first(3)
        }
      end
    rescue StandardError
      []
    end

    def load_items_by_teammate_category
      teammate_ids = @people.map { |person| person[:teammate_id] }.compact
      return {} if teammate_ids.empty?

      EngagementHealthStatus
        .items
        .where(organization: @organization, teammate_id: teammate_ids, category: @signals)
        .group_by { |row| [row.teammate_id, row.category] }
    end

    def item_inputs(item)
      raw = item.respond_to?(:inputs) ? item.inputs : {}
      raw.is_a?(Hash) ? raw.stringify_keys : {}
    end

    def parse_date(value)
      return value.to_date if value.respond_to?(:to_date) && !value.is_a?(String)
      return nil if value.blank?

      Time.zone.parse(value.to_s)&.to_date
    rescue ArgumentError, TypeError
      nil
    end

    def positive_int(value)
      return nil if value.blank?

      int = Integer(value)
      int.positive? ? int : nil
    rescue ArgumentError, TypeError
      nil
    end
  end
end
