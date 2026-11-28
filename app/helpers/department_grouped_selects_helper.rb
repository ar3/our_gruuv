# frozen_string_literal: true

# Optgroups for MAAP object selects: Company-wide first, then departments by
# full unfurled display_name (Parent > Child); records sorted by label within each group.
module DepartmentGroupedSelectsHelper
  def department_grouped_options_for_select(records, selected_id = nil, label_method: :name)
    return "" if records.blank?

    grouped = Array(records).group_by(&:department)
    ordered_keys = grouped.keys.sort_by { |dept| department_sort_key(dept) }

    options = ordered_keys.map do |department|
      label = department_group_label(department)
      choices = grouped[department]
                .sort_by { |record| record.public_send(label_method).to_s.downcase }
                .map { |record| [record.public_send(label_method), record.id] }
      [label, choices]
    end

    grouped_options_for_select(options, selected_id)
  end

  def assignments_grouped_options_for_select(assignments, selected_id = nil)
    department_grouped_options_for_select(assignments, selected_id, label_method: :title)
  end

  def abilities_grouped_options_for_select(abilities, selected_id = nil)
    department_grouped_options_for_select(abilities, selected_id, label_method: :name)
  end

  def titles_grouped_options_for_select(titles, selected_id = nil)
    department_grouped_options_for_select(titles, selected_id, label_method: :external_title)
  end

  # Flat team list: department (unfurled) prefixes each team; sorted by that full label.
  def teams_grouped_options_for_select(teams, selected_id = nil)
    return "" if teams.blank?

    options = Array(teams)
                .map { |team| [team.display_name_with_department, team.id] }
                .sort_by { |label, _id| label.to_s.downcase }

    options_for_select(options, selected_id)
  end

  private

  def department_group_label(department)
    return "Company-wide" if department.blank?

    if respond_to?(:department_hierarchy_display)
      department_hierarchy_display(department).presence || department.display_name
    else
      department.display_name
    end
  end

  def department_sort_key(department)
    return [0, ""] if department.blank?

    [1, department.display_name.to_s.downcase]
  end
end
