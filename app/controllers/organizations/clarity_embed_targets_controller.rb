# frozen_string_literal: true

class Organizations::ClarityEmbedTargetsController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  after_action :verify_authorized

  def index
    authorize Document.new(organization: @organization), :create?

    results = ClarityLibrary::EmbedTargetsSearch.call(
      organization: @organization,
      query: params[:q],
      teammate: current_company_teammate
    )

    render json: {
      results: results.map do |row|
        {
          type: row.type,
          type_label: row.type_label,
          id: row.id,
          label: row.label,
          url: row.url
        }
      end
    }
  end
end
