# frozen_string_literal: true

class Organizations::ClarityAlbumsController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  before_action :set_album, only: %i[show edit update archive manage_documents]
  after_action :verify_authorized
  after_action :verify_policy_scoped, only: :index

  def index
    authorize ClarityAlbum
    @albums = policy_scope(ClarityAlbum).for_organization(@organization).ordered
    @album_tree = ClarityLibrary::AlbumTree.build(@albums)
    @album_counts = ClarityLibrary::AlbumDocumentCounts.call(
      albums: @albums,
      organization: @organization,
      viewable_relation: policy_scope(Document)
    )
    @can_create = ClarityAlbumPolicy.new(pundit_user, ClarityAlbum.new(organization: @organization)).create?
  end

  def show
    authorize @album
    descendant_ids = @album.self_and_descendant_ids
    all_docs = Document.unarchived.for_organization(@organization)
                       .joins(:clarity_album_documents)
                       .where(clarity_album_documents: { clarity_album_id: descendant_ids })
                       .distinct
    @documents = policy_scope(Document).where(id: all_docs.select(:id)).ordered.includes(:clarity_albums, :document_reactions)
    @restricted_document_count = all_docs.count - @documents.size
    child_and_descendant_albums = policy_scope(ClarityAlbum).for_organization(@organization)
                                                            .where(id: @album.descendants.map(&:id))
                                                            .ordered
    @album_tree = ClarityLibrary::AlbumTree.build(child_and_descendant_albums, parent_id: @album.id)
    @album_counts = ClarityLibrary::AlbumDocumentCounts.call(
      albums: child_and_descendant_albums,
      organization: @organization,
      viewable_relation: policy_scope(Document)
    )
    @direct_documents = @documents.select { |document| document.clarity_albums.any? { |album| album.id == @album.id } }
    @quick_view_document = load_quick_view_document(params[:doc])
    @can_edit = policy(@album).update?
    @can_archive = policy(@album).archive?
    @can_create_child = policy(ClarityAlbum.new(organization: @organization, parent_album: @album)).create?
    load_document_association_form!
  end

  def manage_documents
    authorize @album, :manage_documents?
    load_document_association_form!

    if request.patch?
      unless @can_manage_album_documents
        redirect_to organization_clarity_album_path(@organization, @album),
                    alert: "Only people who can publish a document can file it in this #{helpers.clarity_album_label.downcase}."
        return
      end

      ClarityLibrary::SyncAlbumDocuments.call(
        album: @album,
        document_ids: params[:document_ids],
        publishable_ids: @publishable_document_ids.to_a
      )
      redirect_to organization_clarity_album_path(@organization, @album),
                  notice: "Documents in this #{helpers.clarity_album_label.downcase} updated."
    end
  end

  def new
    @album = ClarityAlbum.new(organization: @organization)
    if params[:parent_album_id].present?
      @album.parent_album = policy_scope(ClarityAlbum).find_by(id: params[:parent_album_id])
    end
    authorize @album
    set_available_parents
  end

  def create
    @album = ClarityAlbum.new(album_params.merge(organization: @organization))
    authorize @album
    if @album.save
      redirect_to organization_clarity_album_path(@organization, @album),
                  notice: "#{helpers.clarity_album_label} created."
    else
      set_available_parents
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize @album
    set_available_parents
  end

  def update
    authorize @album
    if @album.update(album_params)
      redirect_to organization_clarity_album_path(@organization, @album),
                  notice: "#{helpers.clarity_album_label} updated."
    else
      set_available_parents
      render :edit, status: :unprocessable_entity
    end
  end

  def archive
    authorize @album
    if @album.archive_blocked?
      redirect_to organization_clarity_album_path(@organization, @album),
                  alert: "Archive is blocked while this #{helpers.clarity_album_label.downcase} still has documents or child #{helpers.clarity_album_label_plural.downcase}."
      return
    end

    @album.archive!
    redirect_to organization_clarity_albums_path(@organization),
                notice: "#{helpers.clarity_album_label} archived."
  end

  private

  def set_album
    @album = policy_scope(ClarityAlbum).for_organization(@organization).find(params[:id])
  end

  def album_params
    params.require(:clarity_album).permit(:name, :parent_album_id)
  end

  def load_quick_view_document(selected_document_id)
    return if selected_document_id.blank?

    document = @documents.find_by(id: selected_document_id)
    return unless document

    document.blocks.load
    document.owner
    document.all_blocks.load
    document
  end

  def load_document_association_form!
    @candidate_documents = policy_scope(Document).for_organization(@organization).ordered.includes(:owner, :viewer)
    @selected_document_ids = @album.clarity_album_documents.pluck(:document_id).to_set
    @publishable_document_ids = @candidate_documents.select { |document| policy(document).manage_albums? }.map(&:id).to_set
    @can_manage_album_documents = @publishable_document_ids.any?
    @direct_documents = @candidate_documents.select { |document| @selected_document_ids.include?(document.id) }
  end

  def set_available_parents
    albums = policy_scope(ClarityAlbum).for_organization(@organization).ordered
    if @album.persisted?
      blocked_ids = [@album.id] + @album.descendants.map(&:id)
      albums = albums.where.not(id: blocked_ids)
    end
    @available_parents = albums
  end
end
