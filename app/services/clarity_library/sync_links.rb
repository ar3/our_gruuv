# frozen_string_literal: true

module ClarityLibrary
  # Replaces DocumentLinks of one linkable_type for a document with the given ids.
  class SyncLinks
    def self.call(document:, linkable_type:, linkable_ids:)
      new(document: document, linkable_type: linkable_type, linkable_ids: linkable_ids).call
    end

    def initialize(document:, linkable_type:, linkable_ids:)
      @document = document
      @linkable_type = linkable_type.to_s
      @linkable_ids = Array(linkable_ids).map(&:presence).compact.map(&:to_i).uniq
    end

    def call
      raise ArgumentError, "unsupported linkable_type" unless DocumentLink::LIVE_LINKABLE_TYPES.include?(@linkable_type)

      valid_ids = valid_linkable_ids
      existing = @document.document_links.where(linkable_type: @linkable_type)
      existing.where.not(linkable_id: valid_ids).find_each(&:destroy!)

      existing_ids = @document.document_links.where(linkable_type: @linkable_type).pluck(:linkable_id)
      (valid_ids - existing_ids).each do |linkable_id|
        @document.document_links.create!(linkable_type: @linkable_type, linkable_id: linkable_id)
      end

      true
    end

    private

    def valid_linkable_ids
      org = @document.organization
      case @linkable_type
      when "Assignment"
        org.assignments.where(id: @linkable_ids).pluck(:id)
      when "Team"
        org.teams.where(id: @linkable_ids).pluck(:id)
      when "CompanyTeammate"
        CompanyTeammate.where(organization_id: org.id, id: @linkable_ids).pluck(:id)
      when "Ability"
        Ability.for_company(org).where(id: @linkable_ids).pluck(:id)
      when "Goal"
        Goal.where(company_id: org.id, id: @linkable_ids).pluck(:id)
      when "Seat"
        Seat.for_organization(org).where(id: @linkable_ids).pluck(:id)
      when "Title"
        Title.for_company(org).where(id: @linkable_ids).pluck(:id)
      when "Aspiration"
        Aspiration.for_company(org).where(id: @linkable_ids).pluck(:id)
      when "Department"
        Department.for_company(org).where(id: @linkable_ids).pluck(:id)
      else
        []
      end
    end
  end
end
