# frozen_string_literal: true

FactoryBot.define do
  factory :document_draft do
    association :document
    company_teammate { document.owner.is_a?(CompanyTeammate) ? document.owner : create(:teammate, :unassigned_employee, organization: document.organization) }
    title { document.title }
    kind { document.kind }
    owner_key { document.owner_key_value }
    blocks_json { document.block_note_initial_content }
    rendered_html { document.rendered_html }
    base_published_at { document.published_at || Time.current }
  end
end
