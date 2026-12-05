# frozen_string_literal: true

module LinkedWork
  class AttachAsana
    Result = Struct.new(:success, :linked_work, :already_linked, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(goal:, teammate:, url: nil, object_type: nil, external_id: nil)
      @goal = goal
      @teammate = teammate
      @url = url
      @object_type = object_type
      @external_id = external_id
      @service = AsanaService.new(teammate)
    end

    def call
      return failure("Connect Asana to attach Linked Work.") unless @service.authenticated?

      resolved = resolve_target
      return failure(resolved[:error]) if resolved[:error]

      snapshot = fetch_snapshot(resolved[:object_type], resolved[:external_id], project_id: resolved[:project_id])
      return failure(snapshot[:error]) if snapshot[:error]

      persist(snapshot[:snapshot])
    end

    private

    def resolve_target
      if @url.present?
        parsed = AsanaWorkUrlParser.parse(@url)
        return { error: "Enter an Asana task or project URL." } unless parsed

        { object_type: parsed.object_type, external_id: parsed.external_id, project_id: parsed.project_id }
      elsif @object_type.present? && @external_id.present?
        unless GoalLinkedWork::OBJECT_TYPES.include?(@object_type.to_s)
          return { error: "Linked Work can attach an Asana task or project." }
        end

        { object_type: @object_type.to_s, external_id: @external_id.to_s, project_id: nil }
      else
        { error: "Paste an Asana URL or choose an Asana task or project." }
      end
    end

    def fetch_snapshot(object_type, external_id, project_id:)
      if object_type == "task"
        result = @service.fetch_task_details(external_id)
        return { error: result[:message] || "Could not load that Asana task." } unless result[:success] && result[:task]

        { snapshot: AsanaSnapshot.from_task(result[:task], project_id: project_id) }
      else
        result = @service.fetch_project_details(external_id)
        return { error: result[:message] || "Could not load that Asana project." } unless result[:success] && result[:project]

        { snapshot: AsanaSnapshot.from_project(result[:project]) }
      end
    end

    def persist(snapshot)
      existing = @goal.goal_linked_works.find_by(
        source: snapshot[:source],
        object_type: snapshot[:object_type],
        external_id: snapshot[:external_id]
      )
      if existing
        existing.apply_snapshot!(snapshot)
        return Result.new(success: true, linked_work: existing, already_linked: true)
      end

      linked_work = @goal.goal_linked_works.create!(
        snapshot.merge(linked_by: @teammate, last_synced_at: Time.current)
      )
      Result.new(success: true, linked_work: linked_work, already_linked: false)
    rescue ActiveRecord::RecordInvalid => e
      failure(e.record.errors.full_messages.to_sentence)
    end

    def failure(message)
      Result.new(success: false, error: message)
    end
  end
end
