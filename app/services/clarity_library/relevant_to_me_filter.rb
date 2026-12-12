# frozen_string_literal: true

module ClarityLibrary
  # Narrows Clarity Library docs to those linked to objects attached to the teammate,
  # or owned by the teammate / a team or department they belong to.
  class RelevantToMeFilter
    def self.apply(docs, teammate:)
      new(docs, teammate: teammate).apply
    end

    def initialize(docs, teammate:)
      @docs = docs
      @teammate = teammate
    end

    def apply
      return @docs.none if @teammate.blank?

      ids = (owner_document_ids + linked_document_ids).uniq
      return @docs.none if ids.empty?

      @docs.where(id: ids)
    end

    private

    def owner_document_ids
      scopes = [
        @docs.where(owner_type: "CompanyTeammate", owner_id: @teammate.id)
      ]
      scopes << @docs.where(owner_type: "Team", owner_id: team_ids) if team_ids.any?
      scopes << @docs.where(owner_type: "Department", owner_id: department_ids) if department_ids.any?

      scopes.flat_map { |scope| scope.unscope(:order, :includes, :preload, :eager_load).pluck(:id) }
    end

    def linked_document_ids
      groups = linkable_groups
      return [] if groups.empty?

      relation = nil
      groups.each do |type, ids|
        part = DocumentLink.where(linkable_type: type, linkable_id: ids)
        relation = relation ? relation.or(part) : part
      end
      relation.distinct.pluck(:document_id)
    end

    def linkable_groups
      groups = []
      groups << ["Assignment", assignment_ids] if assignment_ids.any?
      groups << ["Ability", ability_ids] if ability_ids.any?
      groups << ["Team", team_ids] if team_ids.any?
      groups << ["Department", department_ids] if department_ids.any?
      groups << ["CompanyTeammate", [@teammate.id]]
      groups
    end

    def assignment_ids
      @assignment_ids ||= @teammate.active_assignments.pluck(:id)
    end

    def ability_ids
      @ability_ids ||= @teammate.teammate_milestones.distinct.pluck(:ability_id)
    end

    def team_ids
      @team_ids ||= Array(@teammate.team_ids)
    end

    def department_ids
      @department_ids ||= Document.department_ids_for_teammate(@teammate)
    end
  end
end
