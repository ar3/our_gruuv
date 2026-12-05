# frozen_string_literal: true

FactoryBot.define do
  factory :clarity_album do
    sequence(:name) { |n| "Album #{n}" }
    association :organization
  end
end
