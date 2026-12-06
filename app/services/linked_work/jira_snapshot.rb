# frozen_string_literal: true

module LinkedWork
  class JiraSnapshot
    def self.from_issue(issue, site_url:)
      fields = issue["fields"] || {}
      object_type = epic?(issue) ? "epic" : "task"
      key = issue["key"].to_s
      {
        source: "jira",
        object_type: object_type,
        external_id: issue["id"].presence || key,
        parent_external_id: fields.dig("project", "id").presence || fields.dig("project", "key"),
        title: titled(fields["summary"].presence || key, key),
        url: browse_url(site_url, key),
        assignee_name: fields.dig("assignee", "displayName"),
        due_on: parse_date(fields["duedate"]),
        completed: done_status?(fields)
      }
    end

    def self.from_project(project, site_url:)
      key = project["key"].to_s
      {
        source: "jira",
        object_type: "project",
        external_id: project["id"].presence || key,
        parent_external_id: nil,
        title: project["name"].presence || key.presence || "Untitled Jira project",
        url: browse_url(site_url, key),
        assignee_name: project.dig("lead", "displayName"),
        due_on: nil,
        completed: project["archived"] == true
      }
    end

    def self.epic?(issue)
      type = issue.dig("fields", "issuetype") || issue["issuetype"] || {}
      type["hierarchyLevel"].to_i == 1 || type["name"].to_s.casecmp("epic").zero?
    end

    def self.browse_url(site_url, key)
      base = site_url.to_s.chomp("/")
      return nil if base.blank? || key.blank?

      "#{base}/browse/#{key}"
    end

    def self.done_status?(fields)
      category = fields.dig("status", "statusCategory") || {}
      key = category["key"].to_s.downcase
      name = category["name"].to_s.downcase
      key == "done" || key == "completed" || name == "done"
    end

    def self.titled(summary, key)
      return summary if key.blank? || summary.to_s.include?(key)

      "#{key} #{summary}".strip
    end

    def self.parse_date(value)
      return nil if value.blank?

      Date.parse(value.to_s)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
