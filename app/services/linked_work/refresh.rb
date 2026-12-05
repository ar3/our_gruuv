# frozen_string_literal: true

module LinkedWork
  class Refresh
    Result = Struct.new(:success, :linked_work, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(linked_work:, teammate:)
      @linked_work = linked_work
      @teammate = teammate
    end

    def call
      snapshot = @linked_work.slack? ? fetch_slack_snapshot : fetch_asana_snapshot
      if snapshot[:error]
        @linked_work.mark_sync_error!(snapshot[:error])
        return failure(snapshot[:error])
      end

      @linked_work.apply_snapshot!(snapshot[:snapshot])
      Result.new(success: true, linked_work: @linked_work)
    end

    private

    def fetch_asana_snapshot
      service = AsanaService.new(@teammate)
      return { error: "Connect Asana to refresh Linked Work." } unless service.authenticated?

      if @linked_work.task?
        result = service.fetch_task_details(@linked_work.external_id)
        return { error: result[:message] || "Could not refresh that Asana task." } unless result[:success] && result[:task]

        { snapshot: AsanaSnapshot.from_task(result[:task]) }
      else
        result = service.fetch_project_details(@linked_work.external_id)
        return { error: result[:message] || "Could not refresh that Asana project." } unless result[:success] && result[:project]

        { snapshot: AsanaSnapshot.from_project(result[:project]) }
      end
    end

    def fetch_slack_snapshot
      connection = SlackConnection.new(@teammate)
      return { error: "Connect Slack to refresh Linked Work." } unless connection.connected?
      return { error: "Reconnect Slack to link Lists." } unless connection.lists_ready?

      service = SlackListsService.new(@teammate)
      if @linked_work.task?
        return { error: "That Slack List item is missing its List." } if @linked_work.parent_external_id.blank?

        result = service.fetch_item(@linked_work.parent_external_id, @linked_work.external_id)
        return { error: result[:message] || "Could not refresh that Slack List item." } unless result[:success] && result[:item]

        { snapshot: SlackSnapshot.from_item(result[:item], list: result[:list], team_id: connection.team_id) }
      else
        result = service.fetch_list(@linked_work.external_id)
        return { error: result[:message] || "Could not refresh that Slack List." } unless result[:success] && result[:list]

        { snapshot: SlackSnapshot.from_list(result[:list], team_id: connection.team_id) }
      end
    end

    def failure(message)
      Result.new(success: false, linked_work: @linked_work, error: message)
    end
  end
end
