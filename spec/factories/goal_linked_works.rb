# frozen_string_literal: true

FactoryBot.define do
  factory :goal_linked_work do
    association :goal
    source { "asana" }
    object_type { "task" }
    sequence(:external_id) { |n| "asana-task-#{n}" }
    sequence(:title) { |n| "Linked Asana task #{n}" }
    url { "https://app.asana.com/0/0/#{external_id}" }
    assignee_name { "Alex Owner" }
    due_on { Date.current + 7.days }
    completed { false }
    last_synced_at { Time.current }

    trait :project do
      object_type { "project" }
      sequence(:external_id) { |n| "asana-project-#{n}" }
      sequence(:title) { |n| "Linked Asana project #{n}" }
      url { "https://app.asana.com/0/#{external_id}" }
      assignee_name { nil }
    end

    trait :done do
      completed { true }
    end
  end
end
