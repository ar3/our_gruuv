# frozen_string_literal: true

FactoryBot.define do
  factory :object_maintainer do
    association :maintainable, factory: :assignment
    association :added_by, factory: [ :company_teammate, :assigned_employee ]

    transient do
      company_teammate { nil }
    end

    after(:build) do |membership, evaluator|
      if membership.maintainer.blank?
        teammate = evaluator.company_teammate
        teammate ||= create(:company_teammate, :assigned_employee)
        membership.maintainer = teammate
      end
    end

    trait :for_assignment do
      association :maintainable, factory: :assignment
    end

    trait :for_position do
      association :maintainable, factory: :position
    end

    trait :for_ability do
      association :maintainable, factory: :ability
    end

    trait :team_maintainer do
      after(:build) do |membership, _evaluator|
        org = ObjectMaintainers::MaintainableOrganization.resolve(membership.maintainable)
        membership.maintainer = create(:team, company: org)
      end
    end

    trait :department_maintainer do
      after(:build) do |membership, _evaluator|
        org = ObjectMaintainers::MaintainableOrganization.resolve(membership.maintainable)
        membership.maintainer = create(:department, company: org)
      end
    end
  end
end
