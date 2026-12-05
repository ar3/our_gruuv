# frozen_string_literal: true

module ClarityLibrary
  # Builds accept/reject units for changed fields and blocks between published and draft.
  class DraftAdoptPlan
    Change = Struct.new(
      :key,
      :unit_type,
      :change_type,
      :label,
      :before,
      :after,
      :html,
      :block_uuid,
      keyword_init: true
    )

    def self.call(document:, draft:)
      new(document: document, draft: draft).call
    end

    def initialize(document:, draft:)
      @document = document
      @draft = draft
    end

    def call
      field_changes + block_changes
    end

    private

    def field_changes
      [
        field_change("title", "Title", @document.title.to_s, @draft.title.to_s),
        field_change(
          "kind",
          "Kind",
          Document.kind_label(@document.kind),
          Document.kind_label(@draft.kind.presence || @document.kind)
        ),
        field_change("owner", "Owner", @document.owner_display_name.to_s, draft_owner_label),
        field_change("viewer", "Who can view", @document.viewer_display_name.to_s, draft_viewer_label)
      ].compact
    end

    def field_change(key, label, before, after)
      return nil if before.to_s == after.to_s

      Change.new(
        key: key,
        unit_type: "field",
        change_type: "changed",
        label: label,
        before: before.to_s,
        after: after.to_s,
        html: diff_html(before.to_s, after.to_s),
        block_uuid: nil
      )
    end

    def block_changes
      published = normalize_list(@document.block_note_initial_content)
      draft = normalize_list(@draft.blocks_array)
      published_by_id = published.index_by { |b| b["id"] }
      draft_by_id = draft.index_by { |b| b["id"] }
      changes = []

      draft.each do |block|
        id = block["id"]
        published_block = published_by_id[id]
        if published_block.nil?
          changes << block_change(id, "added", "Added block", "", block_preview(block), nil, block)
        elsif published_block != block
          changes << block_change(
            id,
            "modified",
            "Changed block",
            block_preview(published_block),
            block_preview(block),
            published_block,
            block
          )
        end
      end

      published.each do |block|
        id = block["id"]
        next if draft_by_id[id]

        changes << block_change(id, "removed", "Removed block", block_preview(block), "", block, nil)
      end

      changes
    end

    def block_change(uuid, change_type, label, before, after, before_block, after_block)
      before_md = before_block ? ClarityLibrary::BlockNote::Markdown.from_block(before_block) : before
      after_md = after_block ? ClarityLibrary::BlockNote::Markdown.from_block(after_block) : after
      Change.new(
        key: "block:#{uuid}",
        unit_type: "block",
        change_type: change_type,
        label: label,
        before: before_md.to_s,
        after: after_md.to_s,
        html: diff_html(before_md.to_s, after_md.to_s),
        block_uuid: uuid
      )
    end

    def block_preview(block)
      ClarityLibrary::BlockNote::Markdown.from_block(block).to_s.truncate(80)
    end

    def normalize_list(raw)
      Array(raw).map do |block|
        block = block.deep_stringify_keys if block.respond_to?(:deep_stringify_keys)
        {
          "id" => block["id"].to_s.presence || SecureRandom.uuid,
          "type" => block["type"].to_s,
          "props" => block["props"].is_a?(Hash) ? block["props"] : {},
          "content" => block["content"],
          "children" => block["children"]
        }
      end
    end

    def diff_html(before, after)
      Diffy::Diff.new(
        before,
        after,
        include_plus_and_minus_in_html: true,
        allow_empty_diff: false
      ).to_s(:html)
    end

    def draft_owner_label
      key = @draft.owner_key.presence || @document.owner_key_value
      return @document.owner_display_name.to_s if key.blank? || key == @document.owner_key_value

      type, id = Document.parse_owner_key(key)
      return key.to_s if type.blank?

      case type
      when "CompanyTeammate"
        teammate = CompanyTeammate.find_by(id: id)
        teammate&.person&.display_name.presence || teammate&.person&.full_name.presence || key.to_s
      when "Team"
        Team.find_by(id: id)&.display_name_with_department.presence || key.to_s
      when "Department"
        Department.find_by(id: id)&.display_name.presence || key.to_s
      when "Organization"
        Organization.find_by(id: id)&.display_name.presence || key.to_s
      else
        key.to_s
      end
    end

    def draft_viewer_label
      key = @draft.viewer_key.presence || @document.viewer_key_value
      return @document.viewer_display_name.to_s if key.blank? || key == @document.viewer_key_value
      return "Owners only" if key == Document::VIEWER_OWNER_ONLY_KEY
      return "Everyone everywhere" if key == Document::VIEWER_PUBLIC_KEY

      type, id = Document.parse_owner_key(key)
      return key.to_s if type.blank?

      case type
      when "CompanyTeammate"
        teammate = CompanyTeammate.find_by(id: id)
        teammate&.person&.display_name.presence || teammate&.person&.full_name.presence || key.to_s
      when "Team"
        Team.find_by(id: id)&.display_name_with_department.presence || key.to_s
      when "Department"
        Department.find_by(id: id)&.display_name.presence || key.to_s
      when "Organization"
        org = Organization.find_by(id: id)
        org ? "Everyone at #{org.display_name}" : key.to_s
      else
        key.to_s
      end
    end
  end
end

