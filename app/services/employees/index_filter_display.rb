# frozen_string_literal: true

module Employees
  # Turns Teammates List query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view display sort direction spotlight page controller action organization_id id
      return_url return_text utf8 authenticity_token commit _method preset
    ].freeze

    STATUS_LABELS = {
      "active" => "Active",
      "all_employed" => "All employed",
      "terminated" => "Terminated",
      "follower" => "Followers",
      "huddler" => "Huddlers",
      "unassigned_employee" => "Unassigned",
      "assigned_employee" => "Active Employees"
    }.freeze

    PERMISSION_LABELS = {
      "employment_mgmt" => "Employment Management",
      "employment_create" => "Employment Creation",
      "maap_mgmt" => "MAAP Management",
      "customize_company" => "Customize Company",
      "kudos_rewards" => "Kudos Points & Rewards Management",
      "billing" => "Manage Billing"
    }.freeze

    Pill = Struct.new(:key, :label, keyword_init: true)

    def self.pills(organization:, params:)
      new(organization: organization, params: params).pills
    end

    def initialize(organization:, params:)
      @organization = organization
      @params = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
      @params = @params.with_indifferent_access
    end

    def pills
      result = []
      result.concat(status_pills)
      result.concat(ability_pills)
      result.concat(manager_pills)
      result.concat(department_pills)
      result.concat(permission_pills)

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS -
                 %w[status ability_id min_milestone_level manager_teammate_id department_id permission]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        Array(value).each do |entry|
          next if entry.blank?

          result << Pill.new(key: "#{key}:#{entry}", label: "#{key.humanize}: #{entry}")
        end
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end

    private

    def status_pills
      raw = @params[:status]
      return [] if raw.blank?

      statuses = Array(raw).map(&:to_s).reject(&:blank?)
      return [] if statuses.empty?

      if statuses == ["active"]
        return [Pill.new(key: "status:active", label: STATUS_LABELS["active"])]
      end
      if statuses == ["all_employed"]
        return [Pill.new(key: "status:all_employed", label: STATUS_LABELS["all_employed"])]
      end
      if statuses == ["terminated"]
        return [Pill.new(key: "status:terminated", label: STATUS_LABELS["terminated"])]
      end

      statuses.map do |status|
        Pill.new(key: "status:#{status}", label: STATUS_LABELS.fetch(status, status.humanize))
      end
    end

    def ability_pills
      raw = @params[:ability_id]
      return [] if raw.blank?

      id = raw.to_i
      return [] if id.zero?

      ability = @organization.abilities.find_by(id: id) || Ability.find_by(id: id)
      return [] unless ability

      min_level = @params[:min_milestone_level].to_i
      min_level = 1 unless min_level.between?(1, 5)

      [Pill.new(key: "ability_id:#{id}:#{min_level}", label: "Ability: #{ability.name} (M#{min_level}+)")]
    end

    def manager_pills
      raw = @params[:manager_teammate_id]
      return [] if raw.blank?

      ids = Array(raw).map(&:to_i).reject(&:zero?)
      return [] if ids.empty?

      managers = CompanyTeammate.where(id: ids).includes(:person).index_by(&:id)
      ids.map do |id|
        manager = managers[id]
        label = manager&.person&.display_name.presence || "Manager #{id}"
        Pill.new(key: "manager_teammate_id:#{id}", label: label)
      end
    end

    def department_pills
      raw = @params[:department_id]
      return [] if raw.blank?

      ids = Array(raw).map(&:to_i).reject(&:zero?)
      return [] if ids.empty?

      departments = Department.where(id: ids).index_by(&:id)
      ids.map do |id|
        dept = departments[id]
        Pill.new(key: "department_id:#{id}", label: dept&.name.presence || "Department #{id}")
      end
    end

    def permission_pills
      raw = @params[:permission]
      return [] if raw.blank?

      Array(raw).map(&:to_s).reject(&:blank?).map do |permission|
        Pill.new(
          key: "permission:#{permission}",
          label: PERMISSION_LABELS.fetch(permission, permission.humanize)
        )
      end
    end
  end
end
