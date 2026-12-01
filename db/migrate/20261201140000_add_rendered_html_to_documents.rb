# frozen_string_literal: true

class AddRenderedHtmlToDocuments < ActiveRecord::Migration[7.2]
  def change
    add_column :documents, :rendered_html, :text
  end
end
