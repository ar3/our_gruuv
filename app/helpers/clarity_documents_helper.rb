# frozen_string_literal: true

module ClarityDocumentsHelper
  FRESHNESS_BADGE_CLASSES = {
    "healthy" => "text-bg-success",
    "warning" => "text-bg-warning",
    "needs_attention" => "text-bg-danger"
  }.freeze

  FRESHNESS_LABELS = {
    "healthy" => "Healthy",
    "warning" => "Warning",
    "needs_attention" => "Needs Attention"
  }.freeze

  def document_freshness_label(status)
    FRESHNESS_LABELS.fetch(status.to_s, status.to_s.humanize)
  end

  def document_freshness_badge_class(status)
    FRESHNESS_BADGE_CLASSES.fetch(status.to_s, "text-bg-secondary")
  end

  def document_audit_created_meta(document)
    first_version = document.versions.reorder(created_at: :asc, id: :asc).first
    [
      paper_trail_whodunnit_casual_name(first_version),
      document.created_at
    ]
  end

  def document_audit_last_updated_meta(document)
    last_update = document.versions.where(event: "update").reorder(created_at: :desc, id: :desc).first
    if last_update
      [paper_trail_whodunnit_casual_name(last_update), last_update.created_at]
    else
      first_version = document.versions.reorder(created_at: :asc, id: :asc).first
      [paper_trail_whodunnit_casual_name(first_version), document.updated_at]
    end
  end
end
