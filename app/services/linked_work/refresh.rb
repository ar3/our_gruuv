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
      @service = AsanaService.new(teammate)
    end

    def call
      return failure("Connect Asana to refresh Linked Work.") unless @service.authenticated?
      return failure("Only Asana Linked Work can be refreshed in this phase.") unless @linked_work.asana?

      snapshot = fetch_snapshot
      if snapshot[:error]
        @linked_work.mark_sync_error!(snapshot[:error])
        return failure(snapshot[:error])
      end

      @linked_work.apply_snapshot!(snapshot[:snapshot])
      Result.new(success: true, linked_work: @linked_work)
    end

    private

    def fetch_snapshot
      if @linked_work.task?
        result = @service.fetch_task_details(@linked_work.external_id)
        return { error: result[:message] || "Could not refresh that Asana task." } unless result[:success] && result[:task]

        { snapshot: AsanaSnapshot.from_task(result[:task]) }
      else
        result = @service.fetch_project_details(@linked_work.external_id)
        return { error: result[:message] || "Could not refresh that Asana project." } unless result[:success] && result[:project]

        { snapshot: AsanaSnapshot.from_project(result[:project]) }
      end
    end

    def failure(message)
      Result.new(success: false, linked_work: @linked_work, error: message)
    end
  end
end
