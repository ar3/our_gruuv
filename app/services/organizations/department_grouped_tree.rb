# frozen_string_literal: true

module Organizations
  # Nested department folder tree for Quick View rails (Assignments, Abilities, …).
  # Records must respond to department_id. Ancestors are included when only a
  # deeper department has items.
  class DepartmentGroupedTree
    Node = Struct.new(:department, :items, :children, keyword_init: true)

    def self.build(records)
      new(records).build
    end

    def initialize(records)
      @records = Array(records)
    end

    def build
      by_department_id = Hash.new { |hash, key| hash[key] = [] }
      @records.each { |record| by_department_id[record.department_id] << record }

      departments = load_departments_with_ancestors(by_department_id.keys.compact)
      by_parent = departments.group_by(&:parent_department_id)

      {
        unfiled: by_department_id[nil],
        roots: build_nodes(by_parent, nil, by_department_id)
      }
    end

    private

    def load_departments_with_ancestors(department_ids)
      return [] if department_ids.empty?

      found = Department.where(id: department_ids).index_by(&:id)
      queue = found.values.filter_map(&:parent_department_id).uniq

      while queue.any?
        missing = queue - found.keys
        break if missing.empty?

        Department.where(id: missing).find_each { |department| found[department.id] = department }
        queue = missing.filter_map { |id| found[id]&.parent_department_id }.uniq
      end

      found.values
    end

    def build_nodes(by_parent, parent_id, by_department_id)
      Array(by_parent[parent_id]).sort_by { |department| department.name.to_s.downcase }.filter_map do |department|
        children = build_nodes(by_parent, department.id, by_department_id)
        items = by_department_id[department.id]
        next if items.empty? && children.empty?

        Node.new(department: department, items: items, children: children)
      end
    end
  end
end
