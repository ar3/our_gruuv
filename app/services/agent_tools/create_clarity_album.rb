# frozen_string_literal: true

module AgentTools
  # Creates an album. Duplicate active names under the same parent are rejected.
  class CreateClarityAlbum < Base
    def call(context:, name:, parent_album_path: nil, **_ignored)
      return err("name is required", code: "validation_failed") if name.to_s.strip.blank?
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?

      parent = nil
      if parent_album_path.present?
        parent = RecordPaths.resolve_clarity_album(context, album_path: parent_album_path)
        return err("parent album not found", code: "not_found") if parent.nil?
        return err("parent album not in organization", code: "validation_failed") unless parent.organization_id == context.organization.id
        return err("parent album is archived", code: "validation_failed") if parent.archived?

        context.authorize!(parent, :show?)
      end

      album = ClarityAlbum.new(
        organization: context.organization,
        name: name,
        parent_album: parent
      )
      context.authorize!(album, :create?)
      album.save!

      counts = ClarityLibrary::AlbumDocumentCounts.call(
        albums: [album],
        organization: context.organization,
        viewable_relation: context.policy_scope(Document)
      )
      ok(album: ClarityAlbumSerializers.row(context, album, counts: counts))
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ActiveRecord::RecordInvalid => e
      err(e.record.errors.full_messages.presence || e.message, code: "validation_failed")
    end
  end
end
