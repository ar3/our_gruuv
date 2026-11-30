# frozen_string_literal: true

module ClarityLibrary
  # Replaces DocumentLinks for one Assignment/Team with the given document ids.
  class SyncObjectDocuments
    def self.call(organization:, linkable:, document_ids:)
      new(organization: organization, linkable: linkable, document_ids: document_ids).call
    end

    def initialize(organization:, linkable:, document_ids:)
      @organization = organization
      @linkable = linkable
      @document_ids = Array(document_ids).map(&:presence).compact.map(&:to_i).uniq
    end

    def call
      linkable_type = @linkable.class.base_class.name
      raise ArgumentError, "unsupported linkable" unless DocumentLink::LIVE_LINKABLE_TYPES.include?(linkable_type)

      valid_ids = Document.unarchived.for_organization(@organization).where(id: @document_ids).pluck(:id)
      existing = DocumentLink.where(linkable: @linkable)
      existing.where.not(document_id: valid_ids).find_each(&:destroy!)

      existing_ids = DocumentLink.where(linkable: @linkable).pluck(:document_id)
      (valid_ids - existing_ids).each do |document_id|
        DocumentLink.create!(document_id: document_id, linkable: @linkable)
      end

      true
    end
  end
end
