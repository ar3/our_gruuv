# frozen_string_literal: true

module HealthNudges
  # Insights for health nudge sends + Consult OG usefulness.
  class InsightsAnalytics
    BODY_SOURCE_LABELS = {
      BodySource::SUGGESTED => "Templated",
      BodySource::OG_CONSULTED => "Consulted",
      BodySource::CUSTOM_FROM_SUGGESTED => "Customized",
      BodySource::CUSTOM_FROM_OG_CONSULTED => "Consulted then customized"
    }.freeze

    def self.call(**kwargs) = new(**kwargs).call

    def initialize(organization:, range:, chart_range:)
      @organization = organization
      @range = range
      @chart_range = chart_range
    end

    def call
      sends = load_sends(@range)
      consults = consults_scope(@range).to_a
      chart_sends = load_sends(@chart_range)
      chart_consults = consults_scope(@chart_range)

      {
        sent_count: sends.size,
        consult_count: consults.size,
        consults_completed: consults.count { |c| c.status == "completed" },
        consults_not_sent: consults_not_sent(consults, sends).size,
        body_source_counts: body_source_counts(sends),
        body_source_pie: body_source_pie(sends),
        by_health_object: by_health_object(sends, consults),
        top_nudgers: top_people(sends, metadata_key: "nudger_company_teammate_id"),
        top_managers_nudged: top_people(sends, metadata_key: "manager_company_teammate_id"),
        weekly_chart: weekly_chart(chart_sends, chart_consults, @chart_range)
      }
    end

    private

    def company
      @company ||= @organization.root_company || @organization
    end

    def org_teammate_ids
      @org_teammate_ids ||= begin
        org_ids = [@organization.id, company.id].uniq
        # Include children of the company tree when the insights org is a company root.
        if company.respond_to?(:self_and_descendant_ids)
          org_ids |= Array(company.self_and_descendant_ids)
        end
        CompanyTeammate.where(organization_id: org_ids).pluck(:id)
      end
    end

    def load_sends(range)
      scope = Notification
        .where(
          notification_type: [
            HealthNudges::Service::NOTIFICATION_TYPE,
            HealthNudges::Service::LEGACY_GOALS_NOTIFICATION_TYPE
          ]
        )
        .successful
        .where.not(message_id: nil)
        .where(main_thread_id: nil)
      scope = scope.where(created_at: range) if range
      teammate_id_set = org_teammate_ids.to_set

      scope.find_each.select do |n|
        meta = (n.metadata || {}).stringify_keys
        manager_id = meta["manager_company_teammate_id"].to_i
        nudger_id = meta["nudger_company_teammate_id"].to_i
        notifiable_ok = teammate_id_set.include?(n.notifiable_id) &&
                        n.notifiable_type.to_s.in?(%w[CompanyTeammate Teammate])
        people_ok = teammate_id_set.include?(manager_id) || teammate_id_set.include?(nudger_id) || notifiable_ok
        next false unless people_ok

        health_object = meta["health_object"].presence
        next true if health_object.blank? && n.notification_type == HealthNudges::Service::LEGACY_GOALS_NOTIFICATION_TYPE

        HealthNudges::Registry.valid?(health_object.to_s)
      end
    end

    def consults_scope(range)
      scope = OgConsultation.where(
        organization_id: company.id,
        kind: OgConsultation::HEALTH_NUDGE_KINDS
      )
      scope = scope.where(created_at: range) if range
      scope
    end

    def body_source_counts(sends)
      counts = Hash.new(0)
      sends.each do |n|
        source = n.metadata&.dig("body_source").presence || "unknown"
        counts[source] += 1
      end
      counts
    end

    def body_source_pie(sends)
      body_source_counts(sends)
        .sort_by { |_k, v| -v }
        .map do |source, count|
          {
            name: BODY_SOURCE_LABELS[source] || source.to_s.humanize,
            y: count
          }
        end
    end

    def by_health_object(sends, consults)
      send_counts = Hash.new(0)
      sends.each do |n|
        obj = n.metadata&.dig("health_object").presence
        obj = "goals_health" if obj.blank? && n.notification_type == HealthNudges::Service::LEGACY_GOALS_NOTIFICATION_TYPE
        send_counts[obj || "unknown"] += 1
      end
      consult_counts = consults.group_by(&:kind).transform_values(&:size)
      HealthNudges::Registry::HEALTH_OBJECTS.keys.map do |health_object|
        config = HealthNudges::Registry.fetch(health_object)
        {
          health_object: health_object,
          label: config[:label],
          sent: send_counts[health_object].to_i,
          consults: consult_counts[config[:consult_kind]].to_i
        }
      end
    end

    def top_people(sends, metadata_key:)
      counts = Hash.new(0)
      sends.each do |n|
        id = n.metadata&.dig(metadata_key)
        counts[id.to_i] += 1 if id.present?
      end
      top = counts.sort_by { |_id, c| -c }.first(10)
      return [] if top.blank?

      teammates = CompanyTeammate.where(id: top.map(&:first)).includes(:person).index_by(&:id)
      top.filter_map do |id, count|
        tm = teammates[id]
        next unless tm&.person

        { person: tm.person, company_teammate: tm, count: count }
      end
    end

    def consults_not_sent(consults, sends)
      linked_ids = Set.new
      sends.each do |n|
        id = n.metadata&.dig("og_consultation_id")
        linked_ids << id.to_i if id.present?
      end

      # Fallback link: same nudger+manager+day with consult-based body_source.
      sends_by_key = sends.group_by do |n|
        meta = n.metadata || {}
        [
          meta["nudger_company_teammate_id"].to_i,
          meta["manager_company_teammate_id"].to_i,
          n.created_at.to_date,
          meta["health_object"].to_s
        ]
      end

      consults.select do |c|
        next false unless c.status == "completed"
        next false if linked_ids.include?(c.id)

        health_object = HealthNudges::Registry.health_object_for_consult_kind(c.kind).to_s
        key = [c.triggered_by_teammate_id.to_i, c.subject_id.to_i, c.created_at.to_date, health_object]
        day_sends = Array(sends_by_key[key])
        linked = day_sends.any? do |n|
          source = n.metadata&.dig("body_source")
          source.in?([BodySource::OG_CONSULTED, BodySource::CUSTOM_FROM_OG_CONSULTED])
        end
        !linked
      end
    end

    def weekly_chart(sends, consults, chart_range)
      end_date = chart_range.end.to_date
      start_date = chart_range.begin.to_date
      week_dates = (start_date..end_date).map(&:beginning_of_week).uniq.sort
      categories = week_dates.map { |w| w.strftime("%b %d, %Y") }

      send_by_week = Hash.new(0)
      sends.each { |n| send_by_week[n.created_at.to_date.beginning_of_week] += 1 }
      consult_by_week = Hash.new(0)
      consults.find_each { |c| consult_by_week[c.created_at.to_date.beginning_of_week] += 1 }

      {
        categories: categories,
        series: [
          { name: "Nudges sent", data: week_dates.map { |w| send_by_week[w].to_i } },
          { name: "Consult OG runs", data: week_dates.map { |w| consult_by_week[w].to_i } }
        ]
      }
    end
  end
end
