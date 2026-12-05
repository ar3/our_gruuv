# frozen_string_literal: true

module LinkedWork
  class AttachSlack
    Result = Struct.new(:success, :linked_work, :already_linked, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(goal:, teammate:, url: nil, object_type: nil, external_id: nil, parent_external_id: nil)
      @goal = goal
      @teammate = teammate
      @url = url
      @object_type = object_type
      @external_id = external_id
      @parent_external_id = parent_external_id
      @connection = SlackConnection.new(teammate)
      @service = SlackListsService.new(teammate)
    end

    def call
      return failure("Connect Slack to attach Linked Work.") unless @connection.connected?
      return failure("Reconnect Slack to link Lists.") unless @connection.lists_ready?

      resolved = resolve_target
      return failure(resolved[:error]) if resolved[:error]

      snapshot = fetch_snapshot(resolved)
      return failure(snapshot[:error]) if snapshot[:error]

      persist(snapshot[:snapshot])
    end

    private

    def resolve_target
      if @url.present?
        parsed = SlackListUrlParser.parse(@url)
        return { error: "Enter a Slack List or List item URL." } unless parsed

        { object_type: parsed.object_type, external_id: parsed.external_id, parent_external_id: parsed.parent_external_id, team_id: parsed.team_id }
      elsif @object_type.present? && @external_id.present?
        { object_type: @object_type.to_s, external_id: @external_id.to_s, parent_external_id: @parent_external_id, team_id: @connection.team_id }
      else
        { error: "Paste a Slack List URL or choose a Slack List or item." }
      end
    end

    def fetch_snapshot(resolved)
      if resolved[:object_type] == "task"
        list_id = resolved[:parent_external_id]
        return { error: "That Slack List item is missing its List." } if list_id.blank?

        result = @service.fetch_item(list_id, resolved[:external_id])
        return { error: result[:message] || "Could not load that Slack List item." } unless result[:success] && result[:item]

        { snapshot: SlackSnapshot.from_item(result[:item], list: result[:list], team_id: resolved[:team_id] || @connection.team_id) }
      else
        result = @service.fetch_list(resolved[:external_id])
        return { error: result[:message] || "Could not load that Slack List." } unless result[:success] && result[:list]

        { snapshot: SlackSnapshot.from_list(result[:list], team_id: resolved[:team_id] || @connection.team_id) }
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
