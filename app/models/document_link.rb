# frozen_string_literal: true

class DocumentLink < ApplicationRecord
  has_paper_trail

  # Live in Phase 3. Later phases unlock the rest on Manage links / object surfaces.
  LIVE_LINKABLE_TYPES = %w[Assignment Team].freeze

  COMING_SOON_LINKABLE_TYPES = [
    { type: "CompanyTeammate", label: "Teammates" },
    { type: "Ability", label: "Abilities" },
    { type: "Goal", label: "Goals" },
    { type: "Position", label: "Positions" },
    { type: "Title", label: "Titles" },
    { type: "Aspiration", label: "Values" },
    { type: "Department", label: "Departments" }
  ].freeze

  belongs_to :document, inverse_of: :document_links
  belongs_to :linkable, polymorphic: true

  validates :linkable_type, presence: true, inclusion: { in: LIVE_LINKABLE_TYPES }
  validates :linkable_id, presence: true, uniqueness: { scope: [:document_id, :linkable_type] }
  validate :linkable_belongs_to_document_organization

  private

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
                      when Position
                        linkable.title&.company_id
                      end

    return if linkable_org_id == document.organization_id

    errors.add(:linkable, "must belong to the same organization as the document")
  end
end
