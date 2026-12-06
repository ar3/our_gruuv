# frozen_string_literal: true

module LinkedWork
  class JiraCatalog
    Result = Struct.new(:success, :projects, :epics, :issues, :sites, :cloud_id, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(teammate:, query: nil, cloud_id: nil)
      @teammate = teammate
      @query = query.to_s.strip
      @requested_cloud_id = cloud_id
      @connection = JiraConnection.new(teammate)
      @service = JiraService.new(teammate)
    end

    def call
      return Result.new(success: false, projects: [], epics: [], issues: [], sites: [], error: "Connect Jira to browse Linked Work.") unless @connection.connected?
      return Result.new(success: false, projects: [], epics: [], issues: [], sites: @connection.sites, error: "Reconnect Jira to link work.") unless @connection.work_ready?

      if @requested_cloud_id.present?
        @connection.select_site!(@requested_cloud_id)
        @connection = JiraConnection.new(@teammate.reload)
        @service = JiraService.new(@teammate)
      end

      cloud_id = @connection.cloud_id
      return Result.new(success: false, projects: [], epics: [], issues: [], sites: @connection.sites, cloud_id: cloud_id, error: "Choose a Jira site to browse Linked Work.") if cloud_id.blank?

      projects_result = @service.search_projects(query: @query.presence, cloud_id: cloud_id)
      return Result.new(success: false, projects: [], epics: [], issues: [], sites: @connection.sites, cloud_id: cloud_id, error: projects_result[:message]) unless projects_result[:success]

      issues_result = @service.search_issues(jql: issue_jql, cloud_id: cloud_id)
      return Result.new(success: false, projects: [], epics: [], issues: [], sites: @connection.sites, cloud_id: cloud_id, error: issues_result[:message]) unless issues_result[:success]

      epics = []
      issues = []
      Array(issues_result[:issues]).each do |issue|
        row = issue.merge("title" => JiraSnapshot.from_issue(issue, site_url: @connection.site_url)[:title])
        if JiraSnapshot.epic?(issue)
          epics << row
        else
          issues << row
        end
      end

      Result.new(
        success: true,
        projects: Array(projects_result[:projects]).first(25),
        epics: epics.first(25),
        issues: issues.first(25),
        sites: @connection.sites,
        cloud_id: cloud_id
      )
    end

    private

    def issue_jql
      clauses = []
      if @query.present?
        escaped = @query.gsub('"', '\\"')
        clauses << %((summary ~ "#{escaped}" OR key = "#{escaped.upcase}"))
      else
        clauses << "updated >= -90d"
      end
      "#{clauses.join(' AND ')} ORDER BY updated DESC"
    end
  end
end
