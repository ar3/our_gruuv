# frozen_string_literal: true

# Groups active teams for header switcher dropdowns (department → alpha name).
class TeamsByDepartmentForSwitcher
  def self.call(scope:)
    new(scope: scope).call
  end

  def initialize(scope:)
    @scope = scope
  end

  def call
    teams = @scope.active.includes(:department).left_joins(:department).order(
      Arel.sql("CASE WHEN teams.department_id IS NULL THEN 0 ELSE 1 END"),
      Arel.sql("COALESCE(departments.name, '')"),
      Arel.sql("LOWER(teams.name)")
    ).to_a

    grouped = teams.group_by(&:department)
    ordered = grouped.sort_by { |dept, _| dept ? [1, dept.display_name.to_s.downcase] : [0, ""] }.to_h
    ordered.transform_values { |list| list.sort_by { |t| t.name.to_s.downcase } }
  end
end
