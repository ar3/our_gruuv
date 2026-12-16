# frozen_string_literal: true

class ReplaceGeneralTeamTypeWithDurationTypes < ActiveRecord::Migration[8.0]
  def up
    change_column_default :teams, :team_type, from: "general", to: "long_lived"
    execute "UPDATE teams SET team_type = 'long_lived' WHERE team_type = 'general'"
  end

  def down
    execute "UPDATE teams SET team_type = 'general' WHERE team_type IN ('long_lived', 'short_lived')"
    change_column_default :teams, :team_type, from: "long_lived", to: "general"
  end
end
