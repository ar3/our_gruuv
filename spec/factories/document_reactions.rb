# frozen_string_literal: true

FactoryBot.define do
  factory :document_reaction do
    association :document
    helpfulness { "helpful" }
    trustworthiness { "fully_trustworthy" }

    after(:build) do |reaction|
      if reaction.company_teammate.blank?
        reaction.company_teammate = create(
          :teammate,
          :unassigned_employee,
          organization: reaction.document.organization
        )
      end
    end
  end
end
