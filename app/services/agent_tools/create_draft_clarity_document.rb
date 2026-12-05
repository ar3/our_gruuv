# frozen_string_literal: true

module AgentTools
  # Creates a live owner-only Clarity doc. Viewer cannot be set on create.
  # Optional BlockNote body is stored on the caller's draft, never published here.
  class CreateDraftClarityDocument < Base
    include Rails.application.routes.url_helpers

    EMPTY_BLOCKS = [{ "type" => "paragraph", "content" => [] }].freeze

    def call(
      context:,
      title:,
      kind: "how_to",
      owner_path: nil,
      owner_key: nil,
      viewer_key: nil,
      blocks: nil,
      link_path: nil,
      **_ignored
    )
      return err("title is required", code: "validation_failed") if title.to_s.strip.blank?
      return err("company teammate required", code: "validation_failed") if context.company_teammate.blank?
      return err("viewer cannot be set on create", code: "validation_failed") if viewer_key.present?

      kind_value = kind.to_s.presence || "how_to"
      return err("unknown kind", code: "validation_failed") unless Document::KINDS.include?(kind_value)

      document = Document.new(
        organization: context.organization,
        author_teammate: context.company_teammate,
        title: title.to_s.strip,
        kind: kind_value
      )
      apply_owner!(context, document, owner_path: owner_path, owner_key: owner_key)
      document.assign_viewer_from_key!(Document::VIEWER_OWNER_ONLY_KEY)
      document.blocks_json = EMPTY_BLOCKS
      context.authorize!(document, :create?)

      ActiveRecord::Base.transaction do
        document.save!
        if blocks.present?
          write_draft_body!(context, document, blocks)
        end
        add_optional_link!(context, document, link_path) if link_path.present?
      end

      path = RecordPaths.clarity_document_path(context, document)
      ok(
        path: path,
        redirect_path: edit_organization_clarity_document_path(context.organization, document),
        draft: blocks.present?,
        viewer_key: document.viewer_key_value,
        published: true
      )
    rescue AgentTools::NotAuthorized => e
      err(e.message, code: "not_authorized")
    rescue ArgumentError => e
      err(e.message, code: "validation_failed")
    rescue ActiveRecord::RecordInvalid => e
      err(e.record.errors.full_messages.presence || e.message, code: "validation_failed")
    end

    private

    def apply_owner!(context, document, owner_path:, owner_key:)
      teammate = context.company_teammate
      document.owner = teammate
      document.owner_type = "CompanyTeammate"
      document.owner_id = teammate.id

      key = owner_key.to_s.presence
      if key.blank? && owner_path.present?
        owner = RecordPaths.resolve_goal_owner(context, path: owner_path)
        raise ArgumentError, "owner not found" if owner.nil?

        key = "#{owner[:type]}_#{owner[:id]}"
      end
      return if key.blank?

      document.assign_owner_from_key!(key)
      force_allowed_owner!(context, document)
    end

    def force_allowed_owner!(context, document)
      teammate = context.company_teammate
      return if teammate.can_manage_clarity_library? || teammate.person&.admin? || teammate.person&.og_admin?

      forced = false
      if document.owner_type == "CompanyTeammate" && document.owner_id != teammate.id
        forced = true
      elsif document.owner_type == "Team"
        team = context.organization.teams.find_by(id: document.owner_id)
        forced = !(team&.library_co_owners? || team&.company_teammates&.exists?(id: teammate.id))
      elsif document.owner_type.in?(%w[Department Organization])
        forced = true
      end
      return unless forced

      document.assign_owner_from_key!("CompanyTeammate_#{teammate.id}")
      document.owner = teammate
    end

    def write_draft_body!(context, document, blocks)
      normalized = ClarityLibrary::BlockNote::NormalizeDraftBlocks.call(blocks)
      html = ClarityLibrary::BlockNote::RenderHtml.from_blocks(normalized)
      result = ClarityLibrary::AutosaveDraft.call(
        document: document,
        teammate: context.company_teammate,
        attributes: {
          title: document.title,
          kind: document.kind,
          owner_key: document.owner_key_value,
          viewer_key: document.viewer_key_value,
          blocks_json: normalized,
          rendered_html: html
        }
      )
      raise ArgumentError, result.error.presence || "could not save draft" unless result.ok
    end

    def add_optional_link!(context, document, link_path)
      linkable = RecordPaths.resolve_linkable(context, path: link_path)
      raise ArgumentError, "linked object not found" if linkable.nil?

      link = DocumentLink.new(document: document, linkable: linkable)
      context.authorize!(link, :create?)
      document.document_links.find_or_create_by!(linkable: linkable)
    end
  end
end
