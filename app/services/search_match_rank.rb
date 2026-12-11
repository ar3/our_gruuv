# frozen_string_literal: true

# Ranks a search hit by how closely the displayed name matches the query.
class SearchMatchRank
  EXACT = 0
  STARTS_WITH = 1
  CONTAINS = 2
  PREFIX = 3
  BODY = 4

  def self.score(query, name)
    needle = query.to_s.strip.downcase
    haystack = name.to_s.downcase
    return BODY if needle.blank? || haystack.blank?
    return EXACT if haystack == needle
    return STARTS_WITH if haystack.start_with?(needle)
    return CONTAINS if haystack.include?(needle)

    tokens = needle.split(/\s+/).reject(&:blank?)
    words = haystack.split(/[^\p{Alnum}]+/).reject(&:blank?)
    if tokens.any? && tokens.all? { |token| words.any? { |word| word.start_with?(token) } }
      return PREFIX
    end

    BODY
  end
end
