# frozen_string_literal: true

class AddAnalysisFieldsToLlmInvocations < ActiveRecord::Migration[7.2]
  def change
    add_column :llm_invocations, :effort, :string
    add_column :llm_invocations, :thinking_tokens, :integer
    add_column :llm_invocations, :outcome, :string
    add_column :llm_invocations, :usage_outcome, :string
    add_column :llm_invocations, :accuracy_promoted_count, :integer, default: 0, null: false
    add_column :llm_invocations, :accuracy_dismissed_count, :integer, default: 0, null: false
    add_column :llm_invocations, :outcome_recorded_at, :datetime
  end
end
