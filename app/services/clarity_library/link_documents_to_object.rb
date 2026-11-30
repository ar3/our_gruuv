# frozen_string_literal: true

module ClarityLibrary
  # Ensures the given documents are linked to one Assignment or Team (additive).
  class LinkDocumentsToObject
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

      docs = Document.unarchived.for_organization(@organization).where(id: @document_ids)
      created = 0
      docs.find_each do |document|
        link = document.document_links.find_or_initialize_by(
          linkable_type: linkable_type,
          linkable_id: @linkable.id
        )
        if link.new_record?
          link.save!
          created += 1
        end
      end
      created
    end
  end
end
