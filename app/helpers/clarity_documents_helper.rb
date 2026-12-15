# frozen_string_literal: true

module ClarityDocumentsHelper
  FRESHNESS_BADGE_CLASSES = {
    "healthy" => "text-bg-success",
    "warning" => "text-bg-warning",
    "needs_attention" => "text-bg-danger"
  }.freeze

  FRESHNESS_LABELS = {
    "healthy" => "Healthy",
    "warning" => "Warning",
    "needs_attention" => "Needs Attention"
  }.freeze

  # BlockNote full HTML uses many structural tags/attrs; keep XSS-safe while
  # preserving editor look for static readers.
  CLARITY_BLOCK_NOTE_TAGS = %w[
    div span p h1 h2 h3 h4 h5 h6 a strong b em i u s del ins code pre br hr
    img ul ol li table thead tbody tr th td blockquote label input iframe
    details summary
  ].freeze

  CLARITY_BLOCK_NOTE_ATTRIBUTES = %w[
    id class href src alt title colspan rowspan type checked disabled
    contenteditable role aria-label aria-checked style width height
    loading referrerpolicy allow fullscreen
    data-id data-node-type data-content-type data-level data-checked
    data-background-color data-text-color data-text-alignment
    data-url data-name data-caption data-language data-color-scheme
    data-file-name data-show-preview-button data-preview-width
  ].freeze


  def document_freshness_label(status)
    FRESHNESS_LABELS.fetch(status.to_s, status.to_s.humanize)
  end

  def document_freshness_badge_class(status)
    FRESHNESS_BADGE_CLASSES.fetch(status.to_s, "text-bg-secondary")
  end

  def document_audit_created_meta(document)
    if document.author_teammate
      name = document.author_teammate.person&.casual_name.presence ||
             document.author_teammate.person&.display_name.presence ||
             "Teammate ##{document.author_teammate.id}"
      return [name, document.created_at]
    end

    first_version = document.versions.reorder(created_at: :asc, id: :asc).first
    [
      paper_trail_whodunnit_casual_name(first_version),
      document.created_at
    ]
  end

  def document_audit_last_updated_meta(document)
    last_update = document.versions.where(event: "update").reorder(created_at: :desc, id: :desc).first
    if last_update
      [paper_trail_whodunnit_casual_name(last_update), last_update.created_at]
    else
      first_version = document.versions.reorder(created_at: :asc, id: :asc).first
      [paper_trail_whodunnit_casual_name(first_version), document.updated_at]
    end
  end

  def sanitize_clarity_block_note_html(html)
    fragment = Nokogiri::HTML::DocumentFragment.parse(html.to_s)
    # blocksToFullHTML serializes the live React render; drop editor-only chrome
    # (Edit embed controls, unfinished picker UI) so the reader stays clean.
    fragment.css("[data-clarity-editor-chrome]").remove
    fragment.css("button").remove
    # Legacy exports left the button label as plain text after <button> was stripped.
    fragment.xpath('.//text()[normalize-space()="Edit embed"]').each(&:remove)
    # BlockNote's internal HTML uses button toggles (dead after serialize). Best
    # practice for static readers is semantic <details>/<summary>, collapsed.
    convert_clarity_toggle_wrappers_to_details!(fragment)
    collapse_clarity_toggle_details!(fragment)
    remove_clarity_empty_paragraph_outers!(fragment)

    sanitize(
      fragment.to_html,
      tags: CLARITY_BLOCK_NOTE_TAGS,
      attributes: CLARITY_BLOCK_NOTE_ATTRIBUTES
    )
  end

  # Convert BlockNote editor toggle frames into native disclosure widgets.
  def convert_clarity_toggle_wrappers_to_details!(fragment)
    # Deepest wrappers first so nested toggles stay intact.
    fragment.css("div.bn-toggle-wrapper").to_a.reverse_each do |wrapper|
      slot = clarity_direct_child_with_class(wrapper, "bn-toggle-slot") || wrapper
      content = clarity_direct_child_with_class(slot, "bn-block-content")
      next unless content

      children = clarity_direct_child_with_class(slot, "bn-block-group")
      doc = fragment.document
      details = Nokogiri::XML::Node.new("details", doc)
      details["class"] = "clarity-bn-toggle"
      summary = Nokogiri::XML::Node.new("summary", doc)
      summary["class"] = "clarity-bn-toggle__summary"
      summary.add_child(content)
      details.add_child(summary)
      details.add_child(children) if children
      wrapper.replace(details)
    end
  end

  # Always start collapsed on each visit (no open attr / no localStorage).
  def collapse_clarity_toggle_details!(fragment)
    fragment.css("details").each do |details|
      details.remove_attribute("open")
      classes = details["class"].to_s.split
      classes << "clarity-bn-toggle" unless classes.include?("clarity-bn-toggle")
      details["class"] = classes.join(" ")

      summary = details.children.find { |node| node.element? && node.name == "summary" }
      next unless summary

      summary_classes = summary["class"].to_s.split
      summary_classes << "clarity-bn-toggle__summary" unless summary_classes.include?("clarity-bn-toggle__summary")
      summary["class"] = summary_classes.join(" ")
    end
  end

  def clarity_direct_child_with_class(node, class_name)
    node.children.find do |child|
      child.element? && child["class"].to_s.split.include?(class_name)
    end
  end

  # Editor caret leftovers create large gaps between sibling toggles on show.
  def remove_clarity_empty_paragraph_outers!(fragment)
    fragment.css('.bn-block-content[data-content-type="paragraph"]').to_a.each do |content|
      inline = content.at_css(".bn-inline-content")
      next unless inline
      next unless clarity_inline_content_blank?(inline)

      outer = content.ancestors.find { |node| node["class"].to_s.split.include?("bn-block-outer") }
      next unless outer
      # Keep outers that still hold nested children / media elsewhere.
      next if outer.at_css("details, iframe, img, video, audio, table, hr, .bn-block-group .bn-inline-content")

      outer.remove
    end
  end

  def clarity_inline_content_blank?(inline)
    text = inline.text.to_s.gsub(/\u00a0/, " ").strip
    return true if text.blank? && inline.css("img, a[href], br").empty?

    only_trailing = inline.element_children.all? do |child|
      child["class"].to_s.split.include?("ProseMirror-trailingBreak")
    end
    only_trailing && text.blank?
  end
  private :convert_clarity_toggle_wrappers_to_details!, :collapse_clarity_toggle_details!,
          :clarity_direct_child_with_class, :remove_clarity_empty_paragraph_outers!,
          :clarity_inline_content_blank?

  def clarity_document_has_static_html?(document)
    document.rendered_html.to_s.strip.present?
  end

  def clarity_document_show_block_comments?
    !embed_mode? && !public_clarity_view?
  end

  def clarity_block_comments_path(organization, block)
    organization_comments_path(organization, commentable_type: "Block", commentable_id: block.id)
  end

  def clarity_block_commentable?(block)
    bn = block.settings.is_a?(Hash) ? block.settings["bn"] : nil
    return clarity_block_note_has_reader_content?(bn) if bn.is_a?(Hash)

    block.content.to_s.strip.present? || block.to_markdown.to_s.strip.present?
  end

  # Hide empty caret leftovers so sibling toggles don't render a mile apart.
  def clarity_reader_block_row_visible?(html:, commentable:)
    return true if commentable
    return false if html.blank?

    return true if html.match?(/<(details|iframe|img|video|audio|hr|table|blockquote)\b/i)

    ActionView::Base.full_sanitizer.sanitize(html.to_s).to_s.strip.present?
  end

  def clarity_block_note_has_reader_content?(bn_block)
    bn_block = bn_block.deep_stringify_keys if bn_block.respond_to?(:deep_stringify_keys)
    type = bn_block["type"].to_s
    props = bn_block["props"].is_a?(Hash) ? bn_block["props"] : {}

    return true if %w[image video audio file iframe].include?(type) &&
                   (props["url"].to_s.strip.present? || props["src"].to_s.strip.present?)
    return true if type == "table" && bn_block["content"].present?
    return true if ClarityLibrary::BlockNote::Markdown.inline_text(bn_block["content"]).to_s.strip.present?

    Array(bn_block["children"]).any? { |child| clarity_block_note_has_reader_content?(child) }
  end

  def clarity_reader_block_html(document, block)
    extracted = extract_clarity_block_html(document.rendered_html, block.uuid)
    return sanitize_clarity_block_note_html(extracted) if extracted.present?

    bn = block.settings.is_a?(Hash) ? block.settings["bn"] : nil
    if bn.is_a?(Hash)
      return sanitize_clarity_block_note_html(ClarityLibrary::BlockNote::RenderHtml.from_blocks([bn]))
    end

    nil
  end

  def extract_clarity_block_html(html, uuid)
    return if html.blank? || uuid.blank?

    fragment = Nokogiri::HTML::DocumentFragment.parse(html.to_s)
    node = fragment.at_css(%([data-node-type="blockOuter"][data-id="#{uuid}"]))
    node&.to_html
  end

  # Hover popover copy for the compact (unfurled) react affordance.
  def clarity_document_compact_react_popover_html(document, latest_reaction_by_me:)
    parts = [
      content_tag(
        :p,
        "React to this document. We use this to help ensure all of our content is relevant, up-to-date, and trustworthy.",
        class: "mb-0"
      )
    ]

    if latest_reaction_by_me
      _editor, edited_at = document_audit_last_updated_meta(document)
      reaction_summary = [
        latest_reaction_by_me.helpfulness_label,
        latest_reaction_by_me.trustworthiness_label
      ].join(" · ")
      parts << tag.hr(class: "my-2")
      parts << content_tag(
        :p,
        "Your last reaction: #{reaction_summary} on #{format_time_in_user_timezone(latest_reaction_by_me.created_at)}",
        class: "mb-1 small"
      )
      parts << content_tag(
        :p,
        "Last edited: #{edited_at.present? ? format_time_in_user_timezone(edited_at) : "never"}",
        class: "mb-1 small"
      )
      parts << content_tag(
        :p,
        "Last verified: #{document.verified_at.present? ? format_time_in_user_timezone(document.verified_at) : "never"}",
        class: "mb-0 small"
      )
    end

    safe_join(parts)
  end

  def clarity_library_index_path_with(organization, overrides = {})
    query = request.query_parameters.stringify_keys.merge(overrides.stringify_keys)
    query = query.except("controller", "action", "id", "organization_id")
    query = query.compact_blank
    organization_clarity_documents_path(organization, query)
  end

  def clarity_library_draft_filter_label(filter)
    filter.to_s == "publishable" ? "Has drafts I can publish" : "All"
  end

  def clarity_library_sort_label(sort)
    ClarityLibrary::DocumentsIndex::SORT_OPTIONS.find { |_label, value| value == sort.to_s }&.first || "Name"
  end

  def clarity_library_view_style_label(style)
    case style.to_s
    when "quick_view" then "Quick View"
    when "drafts" then "Drafts"
    when "albums" then clarity_album_label_plural
    else "List"
    end
  end

  def clarity_library_spotlight_label(spotlight)
    case spotlight.to_s
    when "drafts" then "Drafts"
    when "unfiled" then "Unfiled"
    when "albums" then clarity_album_label_plural
    else "None"
    end
  end

  def clarity_document_index_freshness_status(document)
    reactions =
      if document.association(:document_reactions).loaded?
        document.document_reactions.sort_by { |reaction| [ -reaction.created_at.to_f, -reaction.id ] }.first(3)
      end
    ClarityLibrary::FreshnessStatus.call(document, reactions: reactions).status
  end

  def clarity_document_health_icon(document)
    status = clarity_document_index_freshness_status(document)
    css_class = {
      "healthy" => "text-success",
      "warning" => "text-warning",
      "needs_attention" => "text-danger"
    }.fetch(status, "text-secondary")
    label = document_freshness_label(status)

    tag.i(
      class: "bi bi-circle-fill #{css_class}",
      title: label,
      "aria-label": label,
      data: { bs_toggle: "tooltip", bs_title: label }
    )
  end

  def clarity_quick_view_album_open?(node, selected_document, documents_by_album)
    return false if selected_document.blank?

    Array(documents_by_album[node[:album].id]).any? { |document| document.id == selected_document.id } ||
      node[:children].any? { |child| clarity_quick_view_album_open?(child, selected_document, documents_by_album) }
  end

  def clarity_quick_view_index_path(organization, document, album: nil)
    if album
      organization_clarity_album_path(organization, album, doc: document.id)
    else
      clarity_library_index_path_with(organization, view: "quick_view", doc: document.id)
    end
  end

  def clarity_album_document_count_label(direct_count, total_count = nil)
    quick_view_folder_count_label(direct_count, total_count)
  end

  def clarity_quick_view_album_direct_count(node, documents_by_album)
    Array(documents_by_album[node[:album].id]).size
  end

  def clarity_quick_view_album_total_count(node, documents_by_album)
    clarity_quick_view_album_direct_count(node, documents_by_album) +
      Array(node[:children]).sum { |child| clarity_quick_view_album_total_count(child, documents_by_album) }
  end

  def clarity_document_owner_caption(document)
    name = document.owner_display_name
    case document.owner
    when CompanyTeammate
      "teammate #{name}"
    when Team
      "team #{name}"
    when Department
      "department #{name}"
    when Organization
      "organization #{name}"
    else
      name
    end
  end

  def clarity_document_owner_path(organization, document)
    owner = document.owner
    case owner
    when CompanyTeammate
      organization_company_teammate_path(organization, owner)
    when Team
      organization_team_path(organization, owner)
    when Department
      organization_department_path(organization, owner)
    when Organization
      organization_path(owner)
    end
  end

  def clarity_document_dirty_draft_count(document)
    if document.association(:document_drafts).loaded?
      document.document_drafts.count(&:dirty?)
    else
      document.document_drafts.dirty_only.count
    end
  end
end
