# frozen_string_literal: true

FactoryBot.define do
  factory :required_assignment_known_for_now do
    association :teammate, factory: :company_teammate
    association :position
    association :assignment
    revisit_on { RequiredAssignmentKnownForNow.default_revisit_on }
  end
end
