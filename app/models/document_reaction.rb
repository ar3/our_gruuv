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

  # Short labels for the react bar / forms (meaning preserved, wording trimmed).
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

  # Newest reaction per document for one teammate (for unfurled react strips).
  def self.latest_by_document_for(company_teammate:, document_ids:)
    return {} if company_teammate.blank?

    ids = Array(document_ids).compact.uniq
    return {} if ids.empty?

    where(company_teammate_id: company_teammate.id, document_id: ids)
      .newest_first
      .group_by(&:document_id)
      .transform_values(&:first)
  end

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
