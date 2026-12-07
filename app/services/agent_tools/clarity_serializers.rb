# frozen_string_literal: true

module AgentTools
  module ClaritySerializers
    module_function

    def list_row(context, document)
      {
        title: document.title,
        kind: document.kind,
        kind_label: Document.kind_label(document.kind),
        owner: document.owner_display_name,
        path: RecordPaths.clarity_document_path(context, document),
        albums: album_rows(context, document),
        source_system: document.source_system,
        source_id: document.source_id,
        source_url: document.source_url
      }
    end

    def search_row(context, document)
      list_row(context, document).merge(
        snippet: snippet_for(document)
      )
    end

    def document(context, document, teammate:)
      draft = document.document_drafts.find_by(company_teammate: teammate)
      payload = list_row(context, document).merge(
        markdown: document.to_markdown,
        viewer: document.viewer_display_name,
        viewer_key: document.viewer_key_value,
        owner_key: document.owner_key_value,
        blocks: block_summaries(document.block_note_initial_content),
        block_note: document.block_note_initial_content,
        links: link_rows(context, document),
        draft: nil
      )

      if draft&.dirty?
        payload[:draft] = {
          dirty: true,
          title: draft.title,
          kind: draft.kind,
          owner_key: draft.owner_key,
          viewer_key: draft.viewer_key,
          markdown: ClarityLibrary::BlockNote::Markdown.from_blocks(draft.blocks_array),
          blocks: block_summaries(draft.blocks_array),
          block_note: draft.blocks_array,
          conflict: draft.conflict_with_published?
        }
      end

      payload
    end

    def album_rows(context, document)
      document.clarity_albums.reject(&:archived?).map do |album|
        {
          name: album.name,
          path: RecordPaths.clarity_album_path(context, album)
        }
      end
    end

    def link_rows(context, document)
      document.document_links.includes(:linkable).filter_map do |link|
        path = RecordPaths.path_for_linkable(context, link.linkable)
        next if path.blank?

        {
          type: link.linkable_type,
          name: linked_name(link.linkable),
          path: path
        }
      end
    end

    def block_summaries(blocks)
      Array(blocks).map do |block|
        block = block.deep_stringify_keys if block.respond_to?(:deep_stringify_keys)
        {
          id: block["id"],
          type: block["type"],
          markdown: ClarityLibrary::BlockNote::Markdown.from_block(block)
        }
      end
    end

    def snippet_for(document)
      document.blocks.map { |block| block.to_markdown.to_s }.join(" ").squish.truncate(160)
    end

    def linked_name(linkable)
      case linkable
      when Assignment, Goal
        linkable.title
      when Team, Ability, Aspiration
        linkable.name
      when CompanyTeammate
        linkable.person&.display_name.presence || linkable.person&.full_name
      when Seat
        linkable.display_name
      when Title
        linkable.external_title
      when Department
        linkable.display_name
      else
        linkable.try(:display_name).presence || linkable.try(:name)
      end
    end
  end
end
