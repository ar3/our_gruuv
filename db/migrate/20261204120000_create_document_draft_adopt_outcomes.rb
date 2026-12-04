# frozen_string_literal: true

class CreateDocumentDraftAdoptOutcomes < ActiveRecord::Migration[7.1]
  def change
    create_table :document_draft_adopt_outcomes do |t|
      t.references :document, null: false, foreign_key: true
      t.references :author_teammate, null: false, foreign_key: { to_table: :teammates }
      t.references :publisher_teammate, null: false, foreign_key: { to_table: :teammates }
      t.jsonb :decisions, null: false, default: {}
      t.boolean :reverified, null: false, default: false
      t.datetime :published_at, null: false

      t.timestamps
    end

    add_index :document_draft_adopt_outcomes, [:document_id, :published_at],
              name: "index_document_draft_adopt_outcomes_on_doc_and_published"
    add_index :document_draft_adopt_outcomes, :author_teammate_id,
              name: "index_document_draft_adopt_outcomes_on_author"
  end
end
