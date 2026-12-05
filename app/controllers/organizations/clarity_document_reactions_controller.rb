# frozen_string_literal: true

class Organizations::ClarityDocumentReactionsController < Organizations::OrganizationNamespaceBaseController
  include ClarityLibraryDocumentGate

  before_action :authenticate_person!
  before_action :set_document
  before_action :gate_clarity_document_access!
  after_action :verify_authorized

  def create
    authorize @document, :react?

    reaction = @document.document_reactions.build(
      company_teammate: current_company_teammate,
      helpfulness: reaction_params[:helpfulness],
      trustworthiness: reaction_params[:trustworthiness]
    )

    if reaction.save
      redirect_to reaction_redirect_path,
                  notice: "Thanks — your reaction was recorded."
    else
      redirect_to reaction_redirect_path,
                  alert: reaction.errors.full_messages.to_sentence.presence || "Could not save reaction."
    end
  end

  private

  def set_document
    @document = Document.for_organization(@organization).find(params[:clarity_document_id])
  end

  def reaction_params
    params.require(:document_reaction).permit(:helpfulness, :trustworthiness)
  end

  def reaction_redirect_path
    return_to = params[:return_to].to_s
    if return_to.present? && return_to.start_with?("/") && !return_to.start_with?("//")
      return_to
    else
      organization_clarity_document_path(@organization, @document)
    end
  end
end
