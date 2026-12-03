# frozen_string_literal: true

# Hierarchy-ordered active departments for header switcher dropdowns
# (roots first, siblings alpha, children immediately under parents).
class DepartmentsForSwitcher
  Row = Data.define(:department, :depth)

  def self.call(scope:)
    new(scope: scope).call
  end

  def initialize(scope:)
    @scope = scope
  end

  def call
    departments = @scope.active.includes(:parent_department).to_a
    by_parent_id = departments.group_by(&:parent_department_id)

    result = []
    walk = lambda do |parent_id, depth|
      (by_parent_id[parent_id] || []).sort_by { |d| d.name.to_s.downcase }.each do |dept|
        result << Row.new(department: dept, depth: depth)
        walk.call(dept.id, depth + 1)
      end
    end
    walk.call(nil, 0)
    result
  end
end
