# frozen_string_literal: true

module Assignments
  # Compatibility wrapper around Organizations::DepartmentGroupedTree.
  class DepartmentTree
    Node = Organizations::DepartmentGroupedTree::Node

    def self.build(assignments)
      Organizations::DepartmentGroupedTree.build(assignments)
    end
  end
end
