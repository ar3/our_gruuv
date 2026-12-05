# frozen_string_literal: true

class AddViewerAclToDocuments < ActiveRecord::Migration[7.1]
  def up
    add_column :documents, :viewer_type, :string
    add_column :documents, :viewer_id, :bigint
    add_column :documents, :viewer_public, :boolean, null: false, default: false
    add_index :documents, [:viewer_type, :viewer_id], name: "index_documents_on_viewer_type_and_viewer_id"
    add_index :documents, :viewer_public, name: "index_documents_on_viewer_public"

    add_column :document_drafts, :viewer_key, :string

    say_with_time "backfill documents viewer ACL to organization (everyone at company)" do
      execute <<~SQL.squish
        UPDATE documents
        SET viewer_type = 'Organization',
            viewer_id = organization_id,
            viewer_public = FALSE
        WHERE viewer_type IS NULL
          AND viewer_public = FALSE
      SQL
    end
  end

  def down
    remove_index :documents, name: "index_documents_on_viewer_public"
    remove_index :documents, name: "index_documents_on_viewer_type_and_viewer_id"
    remove_column :documents, :viewer_public
    remove_column :documents, :viewer_id
    remove_column :documents, :viewer_type
    remove_column :document_drafts, :viewer_key
  end
end
