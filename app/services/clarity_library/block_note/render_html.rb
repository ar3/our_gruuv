# frozen_string_literal: true

module ClarityLibrary
  module BlockNote
    # Server-side HTML from stored BlockNote JSON, shaped for BlockNote reader CSS.
    # Used when the editor did not submit blocksToFullHTML (or to backfill).
    class RenderHtml
      def self.from_document(document)
        bn_blocks = document.blocks.filter_map do |block|
          bn = block.settings.is_a?(Hash) ? block.settings["bn"] : nil
          next bn if bn.is_a?(Hash)

          {
            "id" => block.uuid,
            "type" => block.block_type == "text" ? "paragraph" : block.block_type,
            "props" => {},
            "content" => plain_to_inline(block.content),
            "children" => []
          }
        end
        from_blocks(bn_blocks)
      end

      def self.from_blocks(blocks)
        inner = Array(blocks).map { |block| block_html(block) }.join
        %(<div class="bn-block-group" data-node-type="blockGroup">#{inner}</div>)
      end

      def self.block_html(block)
        block = block.deep_stringify_keys if block.respond_to?(:deep_stringify_keys)
        id = ERB::Util.html_escape(block["id"].presence || SecureRandom.uuid)
        type = block["type"].to_s.presence || "paragraph"
        props = block["props"].is_a?(Hash) ? block["props"] : {}
        children = Array(block["children"])
        content = inline_html(block["content"])
        level = nil

        content_node =
          case type
          when "heading"
            level = props["level"].to_i
            level = 2 unless (1..6).cover?(level)
            %(<h#{level} class="bn-inline-content">#{content}</h#{level}>)
          when "bulletListItem", "numberedListItem", "toggleListItem"
            %(<p class="bn-inline-content">#{content}</p>)
          when "checkListItem"
            checked = props["checked"] ? ' checked="checked"' : ""
            %(<label><input type="checkbox" disabled="disabled"#{checked} /><span class="bn-inline-content">#{content}</span></label>)
          when "codeBlock"
            %(<pre><code class="bn-inline-content">#{content}</code></pre>)
          when "quote"
            %(<blockquote class="bn-inline-content">#{content}</blockquote>)
          when "divider"
            "<hr />"
          when "image"
            url = ERB::Util.html_escape(props["url"].to_s)
            url.present? ? %(<img src="#{url}" alt="" />) : content
          when "iframe"
            url = ERB::Util.html_escape(props["url"].to_s)
            height = props["height"].to_i
            height = 480 unless height.positive?
            if url.present?
              %(<iframe class="clarity-iframe-frame" src="#{url}" title="Embedded content" loading="lazy" referrerpolicy="no-referrer-when-downgrade" style="width:100%;height:#{height}px;border:1px solid #dee2e6;border-radius:0.375rem;"></iframe>)
            else
              content
            end
          else
            %(<p class="bn-inline-content">#{content}</p>)
          end

        children_html =
          if children.any?
            %(<div class="bn-block-group" data-node-type="blockGroup">#{children.map { |c| block_html(c) }.join}</div>)
          else
            ""
          end

        content_attrs = [%(data-content-type="#{ERB::Util.html_escape(type)}")]
        content_attrs << %(data-level="#{level}") if level
        block_content = %(<div class="bn-block-content" #{content_attrs.join(" ")}>#{content_node}</div>)

        # Match BlockNote external HTML: semantic details/summary, collapsed by default.
        toggleable = type == "toggleListItem" || (type == "heading" && truthy_prop?(props["isToggleable"]))
        body =
          if toggleable
            <<~HTML.gsub(/\n\s*/, "")
              <details class="clarity-bn-toggle">
                <summary class="clarity-bn-toggle__summary">#{block_content}</summary>
                #{children_html}
              </details>
            HTML
          else
            "#{block_content}#{children_html}"
          end

        <<~HTML.gsub(/\n\s*/, "")
          <div class="bn-block-outer" data-node-type="blockOuter" data-id="#{id}">
            <div class="bn-block" data-node-type="blockContainer" data-id="#{id}">
              #{body}
            </div>
          </div>
        HTML
      end

      def self.truthy_prop?(value)
        value == true || value.to_s == "true"
      end

      def self.inline_html(content)
        case content
        when String
          ERB::Util.html_escape(content)
        when Array
          content.map { |node| inline_node_html(node) }.join
        else
          ""
        end
      end

      def self.inline_node_html(node)
        return ERB::Util.html_escape(node.to_s) unless node.is_a?(Hash)

        node = node.deep_stringify_keys if node.respond_to?(:deep_stringify_keys)
        case node["type"].to_s
        when "text"
          text = ERB::Util.html_escape(node["text"].to_s)
          styles = node["styles"].is_a?(Hash) ? node["styles"] : {}
          text = "<strong>#{text}</strong>" if styles["bold"]
          text = "<em>#{text}</em>" if styles["italic"]
          text = "<code>#{text}</code>" if styles["code"]
          text = "<s>#{text}</s>" if styles["strike"]
          text = "<u>#{text}</u>" if styles["underline"]
          text
        when "link"
          href = ERB::Util.html_escape(node["href"].to_s)
          label = inline_html(node["content"])
          href.present? ? %(<a href="#{href}">#{label}</a>) : label
        else
          inline_html(node["content"])
        end
      end

      def self.plain_to_inline(text)
        return [] if text.blank?

        [{ "type" => "text", "text" => text.to_s, "styles" => {} }]
      end
      private_class_method :block_html, :inline_html, :inline_node_html, :plain_to_inline, :truthy_prop?
    end
  end
end
