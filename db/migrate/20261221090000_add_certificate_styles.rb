# frozen_string_literal: true

class AddCertificateStyles < ActiveRecord::Migration[8.0]
  def change
    add_column :teammate_milestones, :certificate_style, :string
    add_column :people, :default_certificate_style, :string
  end
end
