# frozen_string_literal: true

module ClarityDocumentsHelper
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
