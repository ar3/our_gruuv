# frozen_string_literal: true

module CheckInsListHelper
  HEALTH_FILTER_LABELS = {
    "needs_work" => "Needs work",
    "all" => "All required",
    "healthy" => "Healthy",
    "warning" => "Warning",
    "needs_attention" => "Needs Attention"
  }.freeze

  TYPE_FILTER_LABELS = {
    "aspiration" => "Aspiration",
    "assignment" => "Assignment",
    "position" => "Position"
  }.freeze

  def check_ins_list_path_with(organization, **overrides)
    query = {
      health: @health_filter,
      teammate_id: @teammate_filter,
      kind: @kind_filter
    }.merge(overrides).compact
    query.delete(:page)
    organization_check_ins_path(organization, query)
  end

  def check_ins_list_health_filter_label(value)
    HEALTH_FILTER_LABELS.fetch(value.to_s, "Needs work")
  end

  def check_ins_list_type_label(type)
    TYPE_FILTER_LABELS.fetch(type.to_s, type.to_s.humanize)
  end

  def check_ins_list_role_label(role)
    role.to_s == "manager" ? "Manager" : "Employee"
  end

  def check_ins_list_next_step(row)
    return row[:next_step] unless row[:your_side_complete]

    content_tag(:div, class: "d-flex align-items-start gap-1") do
      safe_join(
        [
          up_next_workflow_completion_icon(true),
          content_tag(:div) do
            safe_join(
              [
                content_tag(:div, "Your side is complete", class: "text-success"),
                content_tag(:div, row[:next_step])
              ]
            )
          end
        ]
      )
    end
  end

  def check_ins_list_filter_pills
    pills = []
    pills << check_ins_list_health_filter_label(@health_filter)
    if @teammate_filter.present?
      person = Array(@people_for_filter).find { |row| row[:id].to_s == @teammate_filter.to_s }
      pills << (person ? person[:name] : "Selected person")
    end
    pills << check_ins_list_type_label(@kind_filter) if @kind_filter.present?
    pills
  end
end
