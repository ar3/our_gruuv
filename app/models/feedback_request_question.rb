class FeedbackRequestQuestion < ApplicationRecord
  belongs_to :feedback_request
  belongs_to :rateable, polymorphic: true, optional: true
  has_many :observations, dependent: :nullify

  # Validations (question_text may be blank when created in select_focus; filled in feedback_prompt)
  validates :position, presence: true, uniqueness: { scope: :feedback_request_id }
  validate :rateable_must_be_valid_type

  # Scopes
  scope :ordered, -> { order(:position) }

  # For the feedback_prompt step: show question_text if set, else default by rateable type:
  # - Position: "When I think about my recent experience working with <casual name> I am reminded of the following stories..."
  # - Assignment with sentiment or activity/output outcomes: statements plus quality questions.
  # - Assignment with no sentiment or activity/output outcomes: "When I think about my recent experience of <casual name> being a <assignment>..."
  # - Ability or Aspiration: "When I think about my recent experience of <casual name> demonstrating <name>..."
  def prompt_default_text
    return question_text if question_text.present?
    return '' unless rateable.present?

    subject_name = feedback_request.subject_of_feedback_teammate&.person&.casual_name.presence || 'the subject'

    case rateable_type
    when 'Position'
      "When I think about my recent experience working with #{subject_name} I am reminded of the following stories..."
    when 'Assignment'
      assignment_feedback_default_text(rateable, subject_name)
    when 'Ability', 'Aspiration'
      item_name = rateable.name.presence || 'this'
      "When I think about my recent experience of #{subject_name} demonstrating #{item_name}..."
    else
      ''
    end
  end

  private

  def assignment_feedback_default_text(assignment, subject_name)
    sentiment_outcomes = assignment.assignment_outcomes.where(outcome_type: "sentiment").order(:created_at)
    activity_outcomes = assignment.assignment_outcomes.where(outcome_type: "activity_or_output").order(:created_at)
    parts = []

    sentiment_outcomes.each do |outcome|
      parts << outcome.description
      parts << "When you've seen #{subject_name} in light of #{outcome.description}, do they continually and consistently meet/exceed the expected level of quality we aspire to?"
    end

    activity_outcomes.each do |outcome|
      parts << "When you've seen #{subject_name} deliver #{outcome.description}, do they continually and consistently meet/exceed the expected level of quality we aspire to?"
    end

    return parts.join("\n\n") if parts.any?

    assignment_name = assignment.title.presence || "this assignment"
    "When I think about my recent experience of #{subject_name} being a #{assignment_name}..."
  end

  def rateable_must_be_valid_type
    return if rateable_type.blank? # Optional
    unless ['Assignment', 'Ability', 'Aspiration', 'Position'].include?(rateable_type)
      errors.add(:rateable_type, 'must be Assignment, Ability, Aspiration, or Position')
    end
  end
end
