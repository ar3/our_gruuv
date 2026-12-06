# frozen_string_literal: true

module LinkedWork
  class AttachJira
    Result = Struct.new(:success, :linked_work, :already_linked, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(goal:, teammate:, url: nil, object_type: nil, external_id: nil, cloud_id: nil)
      @goal = goal
      @teammate = teammate
      @url = url
      @object_type = object_type
      @external_id = external_id
      @cloud_id = cloud_id
      @connection = JiraConnection.new(teammate)
      @service = JiraService.new(teammate)
    end

    def call
      return failure("Connect Jira to attach Linked Work.") unless @connection.connected?
      return failure("Reconnect Jira to link work.") unless @connection.work_ready?

      resolved = resolve_target
      return failure(resolved[:error]) if resolved[:error]

      snapshot = fetch_snapshot(resolved)
      return failure(snapshot[:error]) if snapshot[:error]

      persist(snapshot[:snapshot])
    end

    private

    def resolve_target
      if @url.present?
        parsed = JiraWorkUrlParser.parse(@url)
        return { error: "Enter a Jira issue, epic, or project URL." } unless parsed

        site = @connection.site_for_host(parsed.host)
        cloud_id = site&.dig("id") || @cloud_id.presence || @connection.cloud_id
        site_url = site&.dig("url") || parsed.site_url
        { object_type: parsed.object_type, external_id: parsed.external_id, cloud_id: cloud_id, site_url: site_url }
      elsif @object_type.present? && @external_id.present?
        { object_type: @object_type.to_s, external_id: @external_id.to_s, cloud_id: @cloud_id.presence || @connection.cloud_id, site_url: @connection.site_url }
      else
        { error: "Paste a Jira URL or choose a Jira project, epic, or issue." }
      end
    end

    def fetch_snapshot(resolved)
      site_url = resolved[:site_url].presence || @connection.site_url
      if resolved[:object_type].to_s == "project"
        result = @service.fetch_project(resolved[:external_id], cloud_id: resolved[:cloud_id])
        return { error: result[:message] || "Could not load that Jira project." } unless result[:success] && result[:project]

        { snapshot: JiraSnapshot.from_project(result[:project], site_url: site_url) }
      else
        result = @service.fetch_issue(resolved[:external_id], cloud_id: resolved[:cloud_id])
        return { error: result[:message] || "Could not load that Jira issue." } unless result[:success] && result[:issue]

        { snapshot: JiraSnapshot.from_issue(result[:issue], site_url: site_url) }
      end
    end

    def persist(snapshot)
      existing = @goal.goal_linked_works.find_by(source: snapshot[:source], external_id: snapshot[:external_id])
      if existing
        existing.object_type = snapshot[:object_type]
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
