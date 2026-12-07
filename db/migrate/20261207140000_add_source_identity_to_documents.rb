# frozen_string_literal: true

class AddSourceIdentityToDocuments < ActiveRecord::Migration[7.2]
  def change
    add_column :documents, :source_system, :string
    add_column :documents, :source_id, :string
    add_column :documents, :source_url, :string

    add_index :documents,
              [:organization_id, :source_system, :source_id],
              unique: true,
              where: "deleted_at IS NULL AND source_system IS NOT NULL AND source_id IS NOT NULL",
              name: "index_documents_on_unarchived_source_identity"
  end
end
