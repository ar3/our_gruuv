# frozen_string_literal: true

module HealthNudges
  # Builds SuggestedBody / Consult OG "people" hashes from Slack employee entries
  # for single-signal health pages.
  class PeopleFromEntries
    def self.call(entries:, health_object:)
      new(entries: entries, health_object: health_object).call
    end

    def initialize(entries:, health_object:)
      @entries = Array(entries)
      @health_object = health_object.to_s
      @config = Registry.fetch(@health_object)
    end

    def call
      teammate_ids = @entries.map { |e| e[:teammate_id] }.compact
      teammates = CompanyTeammate.where(id: teammate_ids).includes(:person).index_by(&:id)

      @entries.filter_map do |entry|
        teammate = teammates[entry[:teammate_id]]
        next unless teammate

        status = entry[:status].presence || EngagementHealth::WARNING
        short = @config.fetch(:short_title)
        category = primary_category_for(entry)
        {
          teammate: teammate,
          teammate_id: teammate.id,
          name: entry[:name],
          worst_status: status,
          attention_items: attention_items_for(status: status, category: category, short_title: short, detail: entry[:detail])
        }
      end
    end

    private

    def primary_category_for(entry)
      signals = Array(@config[:signals])
      return signals.first if signals.size <= 1

      # Observations: pick the worse of given/received from detail when possible.
      detail = entry[:detail].to_s
      if detail.include?("Given:") && detail.include?("Received:")
        given_bad = detail.match?(/Given:.*Needs Attention|Given: none yet/i)
        received_bad = detail.match?(/Received:.*Needs Attention|Received: none yet/i)
        return EngagementHealth::CATEGORY_OGO_GIVEN if given_bad && !received_bad
        return EngagementHealth::CATEGORY_OGO_RECEIVED if received_bad && !given_bad
      end

      signals.first
    end

    def attention_items_for(status:, category:, short_title:, detail:)
      return [] if status.to_s == EngagementHealth::HEALTHY

      [
        {
          category: category,
          status: status,
          status_label: EngagementHealth::STATUS_LABELS[status],
          short_title: short_title,
          title: short_title,
          opportunity: {
            before: "",
            link_text: detail.to_s.truncate(220),
            after: ""
          }
        }
      ]
    end
  end
end
