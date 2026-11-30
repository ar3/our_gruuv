# frozen_string_literal: true

class DocumentReaction < ApplicationRecord
  HELPFULNESS_VALUES = %w[
    helpful
    not_what_i_needed
    cant_imagine_who
  ].freeze

  TRUSTWORTHINESS_VALUES = %w[
    fully_trustworthy
    unsure_or_minor
    major_issues
  ].freeze

  # Short labels for the sticky react bar / forms (meaning preserved, wording trimmed).
  HELPFULNESS_LABELS = {
    "helpful" => "Helpful",
    "not_what_i_needed" => "May be helpful to others",
    "cant_imagine_who" => "Not useful"
  }.freeze

  TRUSTWORTHINESS_LABELS = {
    "fully_trustworthy" => "Trustworthy",
    "unsure_or_minor" => "Some concerns",
    "major_issues" => "Untrustworthy",
    # Legacy values (pre-merge) still readable in history.
    "not_sure_up_to_date" => "Some concerns",
    "minor_issues" => "Some concerns"
  }.freeze

  POSITIVE_HELPFULNESS = "helpful"
  POSITIVE_TRUSTWORTHINESS = "fully_trustworthy"

  belongs_to :document
  belongs_to :company_teammate

  validates :helpfulness, presence: true, inclusion: { in: HELPFULNESS_VALUES }
  validates :trustworthiness, presence: true, inclusion: { in: TRUSTWORTHINESS_VALUES }

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def negative?
    helpfulness != POSITIVE_HELPFULNESS || trustworthiness != POSITIVE_TRUSTWORTHINESS
  end

  def helpfulness_label
    HELPFULNESS_LABELS.fetch(helpfulness, helpfulness.to_s.humanize)
  end

  def trustworthiness_label
    TRUSTWORTHINESS_LABELS.fetch(trustworthiness, trustworthiness.to_s.humanize)
  end
end
