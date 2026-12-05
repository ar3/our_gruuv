# frozen_string_literal: true

module ClarityLibrary
  # Owned and/or linked Clarity docs for one CompanyTeammate, filtered by a visibility rule.
  class TeammateDocumentLists
    Result = Struct.new(
      :owned_documents,
      :linked_documents,
      :restricted_owned_count,
      :restricted_linked_count,
      keyword_init: true
    )

    def self.call(teammate:, visible:)
      new(teammate: teammate, visible: visible).call
    end

    def initialize(teammate:, visible:)
      @teammate = teammate
      @visible = visible
    end

    def call
      owned = Document.for_organization(@teammate.organization)
        .where(owner_type: "CompanyTeammate", owner_id: @teammate.id)
        .unarchived
        .ordered
        .includes(:owner, :blocks)
        .to_a
      linked = @teammate.clarity_documents.unarchived.ordered.includes(:owner, :blocks).to_a

      visible_owned = owned.select { |document| @visible.call(document) }
      visible_linked = linked.select { |document| @visible.call(document) }

      Result.new(
        owned_documents: visible_owned,
        linked_documents: visible_linked,
        restricted_owned_count: owned.size - visible_owned.size,
        restricted_linked_count: linked.size - visible_linked.size
      )
    end
  end
end
