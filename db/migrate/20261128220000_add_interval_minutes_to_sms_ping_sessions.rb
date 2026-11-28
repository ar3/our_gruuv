# frozen_string_literal: true

class AddIntervalMinutesToSmsPingSessions < ActiveRecord::Migration[8.0]
  def change
    add_column :sms_ping_sessions, :interval_minutes, :integer, null: false, default: 60
  end
end
