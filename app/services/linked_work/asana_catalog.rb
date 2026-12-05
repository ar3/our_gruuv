# frozen_string_literal: true

module LinkedWork
  class AsanaCatalog
    Result = Struct.new(:success, :projects, :tasks, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(teammate:, query: nil)
      @teammate = teammate
      @query = query.to_s.strip
      @service = AsanaService.new(teammate)
    end

    def call
      return Result.new(success: false, projects: [], tasks: [], error: "Connect Asana to browse Linked Work.") unless @service.authenticated?

      workspaces_result = @service.fetch_workspaces
      return Result.new(success: false, projects: [], tasks: [], error: workspaces_result[:message] || "Could not load Asana workspaces.") unless workspaces_result[:success]

      workspaces = Array(workspaces_result[:workspaces]).first(3)
      projects = []
      tasks = []

      workspaces.each do |workspace|
        workspace_gid = workspace["gid"]
        if @query.present?
          project_hits = @service.search_typeahead(workspace_gid, resource_type: "project", query: @query)
          task_hits = @service.search_typeahead(workspace_gid, resource_type: "task", query: @query)
          projects.concat(Array(project_hits[:results])) if project_hits[:success]
          tasks.concat(Array(task_hits[:results])) if task_hits[:success]
        else
          project_list = @service.list_projects(workspace_gid)
          task_list = @service.list_my_incomplete_tasks(workspace_gid)
          projects.concat(Array(project_list[:projects])) if project_list[:success]
          tasks.concat(Array(task_list[:tasks])) if task_list[:success]
        end
      end

      Result.new(
        success: true,
        projects: uniq_by_gid(projects).first(25),
        tasks: uniq_by_gid(tasks).first(25)
      )
    end

    private

    def uniq_by_gid(rows)
      rows.uniq { |row| row["gid"].to_s }
    end
  end
end
