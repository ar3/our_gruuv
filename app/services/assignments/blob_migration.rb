# frozen_string_literal: true

module Assignments
  # Duplicate Assignment handbook / required_activities blobs into Clarity docs +
  # activity_or_output outcomes. Blobs stay untouched until later phases.
  module BlobMigration
    SOURCE_SYSTEM = "assignment_blob_migration"
    REPORT_VERSION = 1
    DEFAULT_ORG_NAME = "CareerPlug"
    DEFAULT_REPORT_DIR = Rails.root.join("tmp/assignment_blob_migration")

    module_function

    def source_id_for(assignment_id)
      "assignment/#{assignment_id}/blob_migration/v1"
    end

    def migrated_document_for(organization, assignment_id)
      Document.unarchived.for_organization(organization).find_by(
        source_system: SOURCE_SYSTEM,
        source_id: source_id_for(assignment_id)
      )
    end

    def already_migrated?(organization, assignment_id)
      migrated_document_for(organization, assignment_id).present?
    end
  end
end
