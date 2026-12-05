# frozen_string_literal: true

class AddAuthorTeammateToDocuments < ActiveRecord::Migration[7.1]
  def change
    add_reference :documents, :author_teammate, foreign_key: { to_table: :teammates }, index: true
  end
end
