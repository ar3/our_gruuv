# frozen_string_literal: true

# Shared Assignment/Team/Teammate/Ability/Goal surfaces: chooser + link existing Clarity docs.
module ClarityLibraryObjectLinking
  extend ActiveSupport::Concern

  def choose_clarity_document
    set_clarity_link_object!
    authorize @clarity_link_object, clarity_link_authorize_query
    assign_clarity_link_view_locals!
    @can_create_clarity_document = DocumentPolicy.new(
      pundit_user,
      Document.new(organization: @organization)
    ).create?
    render "organizations/clarity_library_object_links/choose", layout: "overlay"
  end

  def link_clarity_documents
    set_clarity_link_object!
    authorize @clarity_link_object, clarity_link_authorize_query

    if request.get?
      load_link_clarity_documents_form
      render "organizations/clarity_library_object_links/link_existing", layout: "overlay"
      return
    end

    document_ids = Array(params[:document_ids]).reject(&:blank?)
    visible_ids = policy_scope(Document).for_organization(@organization).where(id: document_ids).pluck(:id)
    ClarityLibrary::SyncObjectDocuments.call(
      organization: @organization,
      linkable: @clarity_link_object,
      document_ids: visible_ids
    )

    redirect_to clarity_link_return_url,
                notice: "Clarity Library links updated for #{clarity_link_object_label}."
  end

  private

  def assign_clarity_link_view_locals!
    @return_url = clarity_link_return_url
    @clarity_link_object_label = clarity_link_object_label
    @clarity_create_document_path = clarity_create_document_path
    @clarity_link_existing_path = clarity_link_existing_path
  end

  def clarity_link_authorize_query
    :show?
  end

  def load_link_clarity_documents_form
    assign_clarity_link_view_locals!
    linked_ids = @clarity_link_object.clarity_documents.pluck(:id).to_set
    @documents = policy_scope(Document)
      .for_organization(@organization)
      .unarchived
      .ordered
      .includes(:owner)
    @selected_document_ids = linked_ids
  end
end
