# frozen_string_literal: true

module CommentsHelper
  COMMENTABLE_SUMMARY_LENGTH = 280

  def comment_block_neighbors(block)
    document = block.document
    return [nil, nil] unless document

    ordered = (block.discarded? ? document.all_blocks : document.blocks).order(:position, :id).to_a
    index = ordered.index { |candidate| candidate.id == block.id }
    return [nil, nil] unless index

    previous_block = index.positive? ? ordered[index - 1] : nil
    next_block = ordered[index + 1]
    [previous_block, next_block]
  end

  def commentable_medium_summary(commentable)
    case commentable
    when Assignment
      commentable_text_summary(commentable.tagline.presence || commentable.handbook.presence || commentable.required_activities)
    when Ability, Aspiration
      commentable_text_summary(commentable.description)
    when Position, Title
      commentable_text_summary(commentable.position_summary)
    when Observation
      commentable_text_summary(commentable.story)
    when TalentDensityStance
      teammate_name = commentable.company_teammate&.person&.display_name
      stance = commentable.stance.to_s.humanize.presence
      [teammate_name, stance, commentable.period_month&.strftime("%B %Y")].compact.join(" · ")
    else
      nil
    end
  end

  def commentable_summary_title(commentable)
    case commentable
    when Assignment
      commentable.title
    when Ability, Aspiration
      commentable.name
    when Position, Title
      commentable.display_name
    when Observation
      "Observation"
    when TalentDensityStance
      "Talent density stance"
    when Block
      commentable.document&.title
    else
      commentable.to_s
    end
  end

  private

  def commentable_text_summary(text)
    cleaned = text.to_s.gsub(/\s+/, " ").strip
    return if cleaned.blank?

    truncate(cleaned, length: COMMENTABLE_SUMMARY_LENGTH)
  end
end
