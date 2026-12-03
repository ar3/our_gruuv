# frozen_string_literal: true

class AddDirtyToDocumentDrafts < ActiveRecord::Migration[7.1]
  def up
    add_column :document_drafts, :dirty, :boolean, null: false, default: false
    add_index :document_drafts, [:document_id, :dirty], name: "index_document_drafts_on_document_and_dirty"

    say_with_time "backfill document_drafts.dirty" do
      DocumentDraft.reset_column_information
      DocumentDraft.includes(:document, document: :blocks).find_each do |draft|
        dirty = draft.differs_from_published?
        draft.update_column(:dirty, dirty) if draft.dirty != dirty
      end
    end
  end

  def down
    remove_index :document_drafts, name: "index_document_drafts_on_document_and_dirty"
    remove_column :document_drafts, :dirty
  end
end
