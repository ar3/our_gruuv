# frozen_string_literal: true

module AgentTools
  # Viewable Clarity Library documents. Filters AND together. Draft text is not listed.
  class ListClarityDocuments < Base
    DEFAULT_LIMIT = ListPagination::DEFAULT_LIMIT

    def call(
      context:,
      query: nil,
      kind: nil,
      album_path: nil,
      owner_path: nil,
      linked_path: nil,
      limit: DEFAULT_LIMIT,
      offset: 0,
      **_ignored
    )
      context.authorize!(context.organization, :show?)
      teammate = context.company_teammate
      return err("company teammate required", code: "validation_failed") if teammate.blank?

      relation = context.policy_scope(Document)
        .for_organization(context.organization)
        .unarchived
        .includes(:owner, :clarity_albums, :blocks, :document_links)

      if kind.present?
        return err("unknown kind", code: "validation_failed") unless Document::KINDS.include?(kind.to_s)

        relation = relation.where(kind: kind.to_s)
      end

      if album_path.present?
        album = RecordPaths.resolve_clarity_album(context, album_path: album_path)
        return err("album not found", code: "not_found") if album.nil?
        return err("album not in organization", code: "validation_failed") unless album.organization_id == context.organization.id

        relation = relation.joins(:clarity_album_documents).where(clarity_album_documents: { clarity_album_id: album.id })
      end

      if owner_path.present?
        owner = RecordPaths.resolve_goal_owner(context, path: owner_path)
        return err("owner not found", code: "not_found") if owner.nil?

        relation = relation.where(owner_type: owner[:type], owner_id: owner[:id])
      end

      if linked_path.present?
        linkable = RecordPaths.resolve_linkable(context, path: linked_path)
        return err("linked object not found", code: "not_found") if linkable.nil?

        relation = relation.joins(:document_links).where(
          document_links: { linkable_type: linkable.class.name, linkable_id: linkable.id }
        )
      end

      documents = relation.ordered.to_a.select { |document| DocumentPolicy.new(context.pundit_user, document).show? }
      if query.present?
        needle = query.to_s.downcase
        documents = documents.select { |document| document.searchable_content.downcase.include?(needle) }
      end

      page = ListPagination.slice(documents, limit: limit, offset: offset)
      ok(
        {
          documents: page[:items].map { |document| ClaritySerializers.list_row(context, document) }
        }.merge(page[:meta])
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ArgumentError => e
      err(e.message, code: "validation_failed")
    end
  end
end
