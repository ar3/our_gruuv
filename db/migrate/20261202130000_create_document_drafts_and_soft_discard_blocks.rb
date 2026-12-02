# frozen_string_literal: true

class CreateDocumentDraftsAndSoftDiscardBlocks < ActiveRecord::Migration[7.1]
  def change
    create_table :document_drafts do |t|
      t.references :document, null: false, foreign_key: true
      t.bigint :company_teammate_id, null: false
      t.jsonb :blocks_json, null: false, default: []
      t.text :rendered_html
      t.string :title
      t.string :kind
      t.string :owner_key
      t.datetime :base_published_at, null: false
      t.timestamps
    end

    add_index :document_drafts, %i[document_id company_teammate_id], unique: true,
              name: "index_document_drafts_on_document_and_teammate"
    add_foreign_key :document_drafts, :teammates, column: :company_teammate_id

    add_column :blocks, :discarded_at, :datetime
    add_index :blocks, :discarded_at
  end
end
