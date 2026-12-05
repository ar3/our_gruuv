# frozen_string_literal: true

class Organizations::ClarityDocumentDraftsController < Organizations::OrganizationNamespaceBaseController
  include ClarityLibraryDocumentGate

  before_action :authenticate_person!
  before_action :set_document
  before_action :gate_clarity_document_access!
  before_action :set_draft
  after_action :verify_authorized

  def review
    authorize @draft, :review?
    unless @draft.dirty?
      redirect_to organization_clarity_document_path(@organization, @document),
                  notice: "No drafted changes to review yet."
      return
    end

    @can_publish = policy(@draft).publish?
    @can_discard = policy(@draft).discard?
    @draft_conflict = @draft.conflict_with_published?
    @draft_author_name = @draft.company_teammate.person.display_name
    @adopt_changes = ClarityLibrary::DraftAdoptPlan.call(document: @document, draft: @draft)
    render "organizations/clarity_documents/review_draft"
  end

  def publish
    authorize @draft, :publish?
    unless @draft.dirty?
      redirect_to organization_clarity_document_path(@organization, @document),
                  notice: "No drafted changes to publish."
      return
    end

    reverify = params[:publish_mode].to_s == "reverify" ||
               ActiveModel::Type::Boolean.new.cast(params[:reverify]) == true
    result = ClarityLibrary::PublishDraft.call(
      document: @document,
      draft: @draft,
      actor: current_company_teammate,
      reverify: reverify,
      force: ActiveModel::Type::Boolean.new.cast(params[:force]) == true,
      decisions: params[:decisions]
    )
    notice =
      if reverify
        "Document published and marked as re-verified."
      else
        "Document published."
      end
    handle_publish_result(result, notice: notice)
  end

  def discard
    authorize @draft, :discard?
    unless @draft.dirty?
      redirect_to edit_organization_clarity_document_path(@organization, @document),
                  notice: "Nothing to discard — your draft matches the published document."
      return
    end

    @draft.destroy
    redirect_to organization_clarity_document_path(@organization, @document),
                notice: "Draft discarded. Readers still see the last published version."
  end

  private

  def set_document
    @document = Document.for_organization(@organization).find(params[:clarity_document_id])
  end

  def set_draft
    @draft = @document.document_drafts.find(params[:id])
  end

  def handle_publish_result(result, notice:)
    if result.ok
      if result.outcome
        redirect_to organization_clarity_document_draft_adopt_outcome_path(@organization, @document, result.outcome),
                    notice: notice
      else
        redirect_to organization_clarity_document_path(@organization, @document), notice: notice
      end
    elsif result.conflict
      redirect_to review_organization_clarity_document_draft_path(@organization, @document, @draft, force_available: 1),
                  alert: result.error
    else
      redirect_to review_organization_clarity_document_draft_path(@organization, @document, @draft),
                  alert: result.error.presence || "Could not publish draft."
    end
  end
end
