# frozen_string_literal: true

class Organizations::ClarityDocumentDraftAdoptOutcomesController < Organizations::OrganizationNamespaceBaseController
  include ClarityLibraryDocumentGate

  before_action :authenticate_person!
  before_action :set_document
  before_action :gate_clarity_document_access!
  before_action :set_outcome
  after_action :verify_authorized

  def show
    authorize @outcome, :show?
  end

  private

  def set_document
    @document = Document.for_organization(@organization).find(params[:clarity_document_id])
  end

  def set_outcome
    @outcome = @document.document_draft_adopt_outcomes.find(params[:id])
  end
end
