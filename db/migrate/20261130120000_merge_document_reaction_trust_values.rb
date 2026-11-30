# frozen_string_literal: true

class MergeDocumentReactionTrustValues < ActiveRecord::Migration[7.2]
  def up
    execute <<~SQL.squish
      UPDATE document_reactions
      SET trustworthiness = 'unsure_or_minor'
      WHERE trustworthiness IN ('not_sure_up_to_date', 'minor_issues')
    SQL
  end

  def down
    execute <<~SQL.squish
      UPDATE document_reactions
      SET trustworthiness = 'not_sure_up_to_date'
      WHERE trustworthiness = 'unsure_or_minor'
    SQL
  end
end
