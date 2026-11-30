# frozen_string_literal: true

class AddClarityLibraryTrustAndReactions < ActiveRecord::Migration[7.2]
  def up
    add_column :documents, :verified_at, :datetime
    add_index :documents, :verified_at

    execute <<~SQL.squish
      UPDATE documents
      SET verified_at = COALESCE(published_at, created_at)
      WHERE verified_at IS NULL
    SQL

    create_table :document_reactions do |t|
      t.references :document, null: false, foreign_key: true
      t.references :company_teammate, null: false, foreign_key: { to_table: :teammates }
      t.string :helpfulness, null: false
      t.string :trustworthiness, null: false
      t.timestamps
    end

    add_index :document_reactions, [:document_id, :created_at]
    add_index :document_reactions, [:document_id, :company_teammate_id]
  end

  def down
    drop_table :document_reactions
    remove_index :documents, :verified_at
    remove_column :documents, :verified_at
  end
end
