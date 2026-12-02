# frozen_string_literal: true

module ClarityLibrary
  # Side-by-side Diffy HTML between published Document and a teammate's draft.
  class DraftDiff
    FieldDiff = Struct.new(:key, :label, :before, :after, :html, :changed, keyword_init: true)

    def self.call(document:, draft:)
      new(document: document, draft: draft).call
    end

    def initialize(document:, draft:)
      @document = document
      @draft = draft
    end

    def call
      [
        field(:title, "Title", @document.title.to_s, @draft.title.to_s),
        field(:kind, "Kind", Document.kind_label(@document.kind), Document.kind_label(@draft.kind.presence || @document.kind)),
        field(:owner, "Owner", @document.owner_display_name.to_s, draft_owner_label),
        field(:body, "Content", published_markdown, draft_markdown)
      ]
    end

    private

    def field(key, label, before, after)
      before_s = before.to_s
      after_s = after.to_s
      changed = before_s != after_s
      html =
        if changed
          Diffy::Diff.new(
            before_s,
            after_s,
            include_plus_and_minus_in_html: true,
            allow_empty_diff: false
          ).to_s(:html)
        else
          ""
        end

      FieldDiff.new(key: key, label: label, before: before_s, after: after_s, html: html, changed: changed)
    end

    def published_markdown
      @document.blocks.map(&:to_markdown).reject(&:blank?).join("\n\n")
    end

    def draft_markdown
      ClarityLibrary::BlockNote::Markdown.from_blocks(@draft.blocks_array)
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
  end
end

