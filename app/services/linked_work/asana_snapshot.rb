# frozen_string_literal: true

module LinkedWork
  class AsanaSnapshot
    def self.from_task(task, project_id: nil)
      project_gid = project_id.presence || task.dig("projects", 0, "gid")
      {
        source: "asana",
        object_type: "task",
        external_id: task["gid"].to_s,
        title: task["name"].presence || "Untitled Asana task",
        url: task["permalink_url"].presence || AsanaService.task_url(task["gid"], project_gid),
        assignee_name: task.dig("assignee", "name"),
        due_on: parse_date(task["due_on"]),
        completed: task["completed"] == true
      }
    end

    def self.from_project(project)
      {
        source: "asana",
        object_type: "project",
        external_id: project["gid"].to_s,
        title: project["name"].presence || "Untitled Asana project",
        url: project["permalink_url"].presence || "https://app.asana.com/0/#{project['gid']}",
        assignee_name: project.dig("owner", "name"),
        due_on: parse_date(project["due_on"].presence || project["due_date"]),
        completed: project["completed"] == true || project["archived"] == true
      }
    end

    def self.parse_date(value)
      return nil if value.blank?

      Date.parse(value.to_s)
    rescue ArgumentError
      nil
    end
  end
end
