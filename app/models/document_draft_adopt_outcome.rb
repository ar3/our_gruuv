# frozen_string_literal: true

# Immutable record of a selective draft publish: what was accepted vs rejected.
class DocumentDraftAdoptOutcome < ApplicationRecord
  belongs_to :document
  belongs_to :author_teammate, class_name: "CompanyTeammate"
  belongs_to :publisher_teammate, class_name: "CompanyTeammate"

  validates :decisions, presence: true
  validates :published_at, presence: true

  scope :newest_first, -> { order(published_at: :desc, id: :desc) }

  def field_decisions
    decisions.fetch("fields", {})
  end

  def block_decisions
    decisions.fetch("blocks", [])
  end

  def accepted_count
    field_decisions.count { |_, row| row["decision"] == "accept" } +
      block_decisions.count { |row| row["decision"] == "accept" }
  end

  def rejected_count
    field_decisions.count { |_, row| row["decision"] == "reject" } +
      block_decisions.count { |row| row["decision"] == "reject" }
  end
end
