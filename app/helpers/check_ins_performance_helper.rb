# frozen_string_literal: true

module CheckInsPerformanceHelper
  def check_ins_performance_pct(value)
    return content_tag(:span, "—", class: "text-muted") if value.nil?

    precision = (value == value.to_i) ? 0 : 1
    "#{number_with_precision(value, precision: precision)}%"
  end

  def check_ins_performance_other_actions(organization, manager_id:)
    [
      {
        label: "Download performance CSV",
        path: organization_check_ins_performance_export_path(organization, manager_id: manager_id),
        icon: "bi-download"
      },
      {
        label: "Back to Check-ins Health",
        path: organization_check_ins_health_path(organization, manager_id: manager_id),
        icon: "bi-heart-pulse"
      }
    ]
  end
end
