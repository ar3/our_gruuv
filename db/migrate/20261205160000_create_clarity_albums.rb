# frozen_string_literal: true

class CreateClarityAlbums < ActiveRecord::Migration[7.2]
  def change
    create_table :clarity_albums do |t|
      t.references :organization, null: false, foreign_key: true
      t.references :parent_album, foreign_key: { to_table: :clarity_albums }
      t.string :name, null: false
      t.datetime :deleted_at
      t.timestamps
    end

    add_index :clarity_albums, [:organization_id, :deleted_at]
    add_index :clarity_albums, [:organization_id, :parent_album_id]

    create_table :clarity_album_documents do |t|
      t.references :clarity_album, null: false, foreign_key: true
      t.references :document, null: false, foreign_key: true
      t.timestamps
    end

    add_index :clarity_album_documents, [:clarity_album_id, :document_id], unique: true, name: "index_clarity_album_documents_unique"
  end
end
