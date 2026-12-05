# frozen_string_literal: true

module LinkedWork
  class SlackSnapshot
    DONE_VALUES = %w[done complete completed true yes checked].freeze

    def self.from_list(list, team_id: nil)
      list_id = list["id"].to_s
      {
        source: "slack",
        object_type: "project",
        external_id: list_id,
        parent_external_id: nil,
        title: list["title"].presence || list["name"].presence || "Untitled Slack List",
        url: list["permalink"].presence || list_url(list_id, team_id: team_id),
        assignee_name: nil,
        due_on: nil,
        completed: list["is_archived"] == true || list["archived"] == true
      }
    end

    def self.from_item(item, list:, team_id: nil)
      list_id = (item["list_id"] || list&.dig("id")).to_s
      fields = Array(item["fields"])
      {
        source: "slack",
        object_type: "task",
        external_id: item["id"].to_s,
        parent_external_id: list_id,
        title: item_title(fields) || "Untitled Slack List item",
        url: item_url(list_id, item["id"], team_id: team_id, list_url: list&.dig("permalink")),
        assignee_name: item_assignee(fields),
        due_on: item_due_on(fields),
        completed: item_completed?(item, fields)
      }
    end

    def self.list_url(list_id, team_id:)
      team = team_id.presence || "T"
      "https://app.slack.com/lists/#{team}/#{list_id}"
    end

    def self.item_url(list_id, item_id, team_id:, list_url: nil)
      base = list_url.presence || list_url(list_id, team_id: team_id)
      "#{base}#{base.include?('?') ? '&' : '?'}record_id=#{item_id}"
    end

    def self.item_title(fields)
      titled = fields.find { |field| field["key"].to_s.downcase.include?("title") || field["key"].to_s.downcase == "name" }
      text_of(titled) || fields.filter_map { |field| text_of(field) }.first
    end

    def self.item_assignee(fields)
      field = fields.find { |row| row["key"].to_s.downcase.match?(/assign|owner|person|user/) }
      return nil unless field

      text_of(field)
    end

    def self.item_due_on(fields)
      field = fields.find { |row| row["key"].to_s.downcase.match?(/due|date/) }
      value = field && (field["date"] || field["value"] || field["text"])
      return nil if value.blank?

      Date.parse(value.to_s)
    rescue ArgumentError, TypeError
      nil
    end

    def self.item_completed?(item, fields)
      return true if item["archived"] == true || item["is_archived"] == true

      status = fields.find { |row| row["key"].to_s.downcase.match?(/status|done|complete|todo/) }
      return false unless status

      value = status["checkbox"]
      return value == true if [true, false].include?(value)

      DONE_VALUES.include?(text_of(status).to_s.downcase)
    end

    def self.text_of(field)
      return nil unless field

      field["text"].presence || field["value"].presence&.to_s
    end
  end
end
