# frozen_string_literal: true

module ClarityLibrary
  module BlockNote
    # Best-effort BlockNote JSON → markdown for read/MCP surfaces.
    class Markdown
      def self.from_blocks(blocks)
        Array(blocks).map { |block| from_block(block) }.reject(&:blank?).join("\n\n")
      end

      def self.from_block(block)
        return "" if block.blank?

        type = block["type"].to_s
        props = block["props"].is_a?(Hash) ? block["props"] : {}
        children = Array(block["children"])
        inline = inline_text(block["content"])

        body =
          case type
          when "heading"
            level = props["level"].to_i
            level = 2 unless (1..6).cover?(level)
            "#{"#" * level} #{inline}".rstrip
          when "bulletListItem"
            "- #{inline}"
          when "numberedListItem"
            "1. #{inline}"
          when "checkListItem"
            marker = props["checked"] ? "x" : " "
            "- [#{marker}] #{inline}"
          when "toggleListItem"
            "> #{inline}"
          when "codeBlock"
            lang = props["language"].presence || ""
            "```#{lang}\n#{inline}\n```"
          when "quote"
            "> #{inline}"
          when "divider"
            "---"
          when "image"
            url = props["url"].presence || props["src"].presence
            url.present? ? "![#{inline.presence || "image"}](#{url})" : inline
          when "iframe"
            url = props["url"].presence
            url.present? ? "[embed](#{url})" : inline
          when "video", "audio", "file"
            url = props["url"].presence || props["name"].presence
            url.present? ? "[#{type}: #{inline.presence || url}](#{url})" : inline
          when "table"
            table_markdown(block["content"])
          else
            inline
          end


        child_md = from_blocks(children)
        [body, child_md].reject(&:blank?).join("\n\n")
      end

      def self.inline_text(content)
        case content
        when String
          content
        when Array
          content.map { |node| inline_node_text(node) }.join
        when Hash
          # TableContent or similar — ignore here; table handler uses raw content.
          ""
        else
          ""
        end
      end

      def self.inline_node_text(node)
        return node.to_s unless node.is_a?(Hash)

        case node["type"].to_s
        when "text"
          text = node["text"].to_s
          styles = node["styles"].is_a?(Hash) ? node["styles"] : {}
          text = "**#{text}**" if styles["bold"]
          text = "*#{text}*" if styles["italic"]
          text = "`#{text}`" if styles["code"]
          text = "~~#{text}~~" if styles["strike"]
          text
        when "link"
          label = inline_text(node["content"])
          href = node["href"].to_s
          href.present? ? "[#{label}](#{href})" : label
        else
          inline_text(node["content"])
        end
      end

      def self.table_markdown(content)
        return "" unless content.is_a?(Hash)

        rows = Array(content["rows"])
        return "" if rows.empty?

        lines = rows.map do |row|
          cells = Array(row["cells"]).map { |cell| inline_text(cell) }
          "| #{cells.join(" | ")} |"
        end
        header_sep = "| #{Array.new(Array(rows.first["cells"]).size, "---").join(" | ")} |"
        ([lines.first, header_sep] + lines.drop(1)).join("\n")
      end
      private_class_method :inline_node_text, :table_markdown
    end
  end
end
