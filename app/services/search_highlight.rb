# frozen_string_literal: true

# Marks query matches in a displayed name or title.
class SearchHighlight
  def self.html(text, query)
    raw = text.to_s
    tokens = query.to_s.strip.split(/\s+/).reject(&:blank?)
    return ERB::Util.html_escape(raw) if raw.blank? || tokens.empty?

    ranges = []
    tokens.each do |token|
      pattern = /#{Regexp.escape(token)}/i
      raw.to_enum(:scan, pattern).each do
        match = Regexp.last_match
        ranges << [match.begin(0), match.end(0)]
      end
    end
    return ERB::Util.html_escape(raw) if ranges.empty?

    merged = ranges.sort_by(&:first).each_with_object([]) do |range, acc|
      if acc.any? && range.first <= acc.last.last
        acc.last[1] = [acc.last.last, range.last].max
      else
        acc << range.dup
      end
    end

    html = +""
    cursor = 0
    merged.each do |start_at, end_at|
      html << ERB::Util.html_escape(raw[cursor...start_at])
      html << %(<mark class="search-hit-mark">)
      html << ERB::Util.html_escape(raw[start_at...end_at])
      html << "</mark>"
      cursor = end_at
    end
    html << ERB::Util.html_escape(raw[cursor..])
    html.html_safe
  end
end
