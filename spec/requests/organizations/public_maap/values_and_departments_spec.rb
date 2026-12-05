# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Public MAAP Values and Departments Clarity docs", type: :request do
  let(:company) { create(:organization) }
  let(:aspiration) { create(:aspiration, company: company, name: "Customer First") }
  let(:department) { create(:department, company: company, name: "Support") }

  it "shows only public-ACL linked docs on Public MAAP Value show and hides restricted docs" do
    owner = create(:teammate, :unassigned_employee, organization: company)
    public_doc = create(:document, :with_text_block, :public_everywhere, organization: company, owner: owner, title: "Public Value Guide")
    public_doc.document_links.create!(linkable: aspiration)
    org_doc = create(:document, :with_text_block, organization: company, owner: owner, title: "Org Value Guide")
    org_doc.document_links.create!(linkable: aspiration)

    get organization_public_maap_aspiration_path(company, aspiration)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Public Clarity docs")
    expect(response.body).to include("Public Value Guide")
    expect(response.body).not_to include("Org Value Guide")
    expect(response.body).not_to include("restricted Clarity document")
  end

  it "hides the Value Clarity block when no public-ACL docs are linked" do
    owner = create(:teammate, :unassigned_employee, organization: company)
    org_doc = create(:document, :with_text_block, organization: company, owner: owner, title: "Internal Value Guide")
    org_doc.document_links.create!(linkable: aspiration)

    get organization_public_maap_aspiration_path(company, aspiration)

    expect(response).to have_http_status(:success)
    expect(response.body).not_to include("Public Clarity docs")
    expect(response.body).not_to include("Internal Value Guide")
  end

  it "shows only public-ACL linked docs on Public MAAP Department show" do
    owner = create(:teammate, :unassigned_employee, organization: company)
    public_doc = create(:document, :with_text_block, :public_everywhere, organization: company, owner: owner, title: "Public Department Guide")
    public_doc.document_links.create!(linkable: department)
    org_doc = create(:document, :with_text_block, organization: company, owner: owner, title: "Org Department Guide")
    org_doc.document_links.create!(linkable: department)

    get organization_public_maap_department_path(company, department)

    expect(response).to have_http_status(:success)
    expect(response.body).to include("Public Clarity docs")
    expect(response.body).to include("Public Department Guide")
    expect(response.body).not_to include("Org Department Guide")
    expect(response.body).not_to include("restricted Clarity document")
  end
end
