# frozen_string_literal: true

class DocumentReaction < ApplicationRecord
  HELPFULNESS_VALUES = %w[
    helpful
    not_what_i_needed
    cant_imagine_who
  ].freeze

  TRUSTWORTHINESS_VALUES = %w[
    fully_trustworthy
    not_sure_up_to_date
    minor_issues
    major_issues
  ].freeze

  HELPFULNESS_LABELS = {
    "helpful" => "Helpful",
    "not_what_i_needed" => "Not what I needed, but could help someone",
    "cant_imagine_who" => "Can't imagine who this helps"
  }.freeze

  TRUSTWORTHINESS_LABELS = {
    "fully_trustworthy" => "Fully trustworthy",
    "not_sure_up_to_date" => "Not sure it's fully up to date",
    "minor_issues" => "Minor issues",
    "major_issues" => "Major issues / untrustworthy"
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
