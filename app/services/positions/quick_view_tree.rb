# frozen_string_literal: true

module Positions
  # Nested Quick View rail: departments → titles → positions.
  # Titles come from PositionsQuery#titles_for_index (positions already attached).
  class QuickViewTree
    DepartmentNode = Struct.new(:department, :titles, :children, keyword_init: true)
    TitleNode = Struct.new(:title, :positions, keyword_init: true)

    def self.build(titles)
      new(titles).build
    end

    def initialize(titles)
      @titles = Array(titles)
    end

    def build
      by_department_id = Hash.new { |hash, key| hash[key] = [] }
      @titles.each { |title| by_department_id[title.department_id] << title }

      departments = load_departments_with_ancestors(by_department_id.keys.compact)
      by_parent = departments.group_by(&:parent_department_id)

      {
        unfiled: title_nodes_for(by_department_id[nil]),
        roots: build_department_nodes(by_parent, nil, by_department_id)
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

    def build_department_nodes(by_parent, parent_id, by_department_id)
      Array(by_parent[parent_id]).sort_by { |department| department.name.to_s.downcase }.filter_map do |department|
        children = build_department_nodes(by_parent, department.id, by_department_id)
        titles = title_nodes_for(by_department_id[department.id])
        next if titles.empty? && children.empty?

        DepartmentNode.new(department: department, titles: titles, children: children)
      end
    end

    def title_nodes_for(titles)
      Array(titles).sort_by { |title| title.external_title.to_s.downcase }.map do |title|
        TitleNode.new(title: title, positions: Array(title.positions))
      end
    end
  end
end
