# frozen_string_literal: true

class DocumentLink < ApplicationRecord
  has_paper_trail

  # Live link types. Later phases unlock the rest on Manage links / object surfaces.
  LIVE_LINKABLE_TYPES = %w[Assignment Team CompanyTeammate Ability Goal Seat Title Aspiration Department].freeze

  COMING_SOON_LINKABLE_TYPES = [].freeze

  belongs_to :document, inverse_of: :document_links
  belongs_to :linkable, polymorphic: true

  after_commit :refresh_document_search_index

  validates :linkable_type, presence: true, inclusion: { in: LIVE_LINKABLE_TYPES }
  validates :linkable_id, presence: true, uniqueness: { scope: [:document_id, :linkable_type] }
  validate :linkable_belongs_to_document_organization

  private

  def refresh_document_search_index
    document&.update_pg_search_document
    linkable.update_pg_search_document if linkable.is_a?(Assignment)
  end

  def linkable_belongs_to_document_organization
    return if document.blank? || linkable.blank?

    linkable_org_id = case linkable
                      when Assignment, Department, Team
                        linkable.company_id
                      when Organization
                        linkable.id
                      when CompanyTeammate
                        linkable.organization_id
                      when Ability, Aspiration, Goal, Title
                        linkable.company_id
                      when Position, Seat
                        linkable.title&.company_id
                      end

    return if linkable_org_id == document.organization_id

    errors.add(:linkable, "must belong to the same organization as the document")
  end
end
