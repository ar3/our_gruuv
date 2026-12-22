# frozen_string_literal: true

# Picks "a" or "an" for the word or phrase that follows it.
#
#   IndefiniteArticle.for("Exceptional")                   # => "an"
#   IndefiniteArticle.for("Strong")                        # => "a"
#   IndefiniteArticle.for("Exceptional", capitalize: true) # => "An"
#
# Works from spelling, which is right for nearly all OGO labels, with a short
# list of common exceptions. Leading non-letters (quotes, bullets) are ignored.
module IndefiniteArticle
  # Starts with a vowel letter but a consonant sound: "a user", "a unicorn", "a one-time".
  CONSONANT_SOUND = /\A(uni|use|usu|eu|one|once)/i
  # Starts with a consonant letter but a vowel sound: "an hour", "an honest".
  VOWEL_SOUND = /\A(hour|honest|honou?r|heir)/i

  def self.for(word, capitalize: false)
    article = article_for(word.to_s.sub(/\A[^[:alpha:]]+/, ""))
    capitalize ? article.capitalize : article
  end

  def self.article_for(word)
    return "a" if word.empty?
    return "an" if word.match?(VOWEL_SOUND)
    return "a" if word.match?(CONSONANT_SOUND)

    word.match?(/\A[aeiou]/i) ? "an" : "a"
  end
  private_class_method :article_for
end
