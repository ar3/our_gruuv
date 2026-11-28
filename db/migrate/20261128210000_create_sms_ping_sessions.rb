# frozen_string_literal: true

class CreateSmsPingSessions < ActiveRecord::Migration[8.0]
  def change
    create_table :sms_ping_sessions do |t|
      t.string :from_phone, null: false
      t.integer :target_count, null: false
      t.integer :next_ping, null: false, default: 1
      t.boolean :active, null: false, default: true
      t.datetime :last_pinged_at

      t.timestamps
    end

    add_index :sms_ping_sessions, :from_phone, unique: true
    add_index :sms_ping_sessions, :active
  end
end
