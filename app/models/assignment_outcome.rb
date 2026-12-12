# frozen_string_literal: true

class AssignmentOutcome < ApplicationRecord
  # Constants
  TYPES = %w[quantitative sentiment activity_or_output].freeze
  TYPE_LABELS = {
    "quantitative" => "Quantitative",
    "sentiment" => "Sentiment",
    "activity_or_output" => "Required Activity/Output"
  }.freeze
  GROUP_HEADINGS = {
    "quantitative" => "Quantitative Outcomes",
    "sentiment" => "Sentiment Outcomes",
    "activity_or_output" => "Required Activities/Outputs"
  }.freeze
  ACTIVITY_OR_OUTPUT_TYPE_CAPTION = "Things those taking on this Assignment will likely do?... Put that in a handbook document, not on the required outcomes list... prefer to manage by quantitative or sentiment outcomes whenever possible.".freeze
  REQUIRED_ACTIVITIES_TRANSITION_CAPTION = "We will be transitioning these to activity-based outcomes.".freeze

  # Associations
  belongs_to :assignment
  has_many :team_primary_outcomes, dependent: :destroy

  # Validations
  validates :description, presence: true
  validates :assignment, presence: true
  validates :outcome_type, inclusion: { in: TYPES, allow_blank: false }
  validates :management_relationship_filter, inclusion: { in: %w[direct_employee direct_manager no_relationship] }, allow_blank: true
  validates :team_relationship_filter, inclusion: { in: %w[same_team different_team] }, allow_blank: true
  validates :consumer_assignment_filter, inclusion: { in: %w[active_consumer not_consumer] }, allow_blank: true

  # Keep Assignment multisearch content in sync when outcome text changes
  # (pg_search only refreshes the parent document on parent save by default).
  after_commit :refresh_assignment_pg_search_document

  def self.type_label(type)
    TYPE_LABELS[type.to_s] || type.to_s.titleize
  end

  def self.type_options
    TYPES.map { |type| [type_label(type), type] }
  end

  def self.group_heading(type)
    GROUP_HEADINGS[type.to_s] || type_label(type)
  end

  def self.grouped_for_display(outcomes)
    grouped = Array(outcomes).group_by { |item| outcome_type_for(item) }
    ordered_types = TYPES + (grouped.keys - TYPES)

    ordered_types.filter_map do |type|
      items = grouped[type]
      next if items.blank?

      {
        type: type,
        heading: group_heading(type),
        items: items.sort_by { |item| alphanumeric_sort_key(outcome_description_for(item)) }
      }
    end
  end

  def self.sorted_for_display(outcomes)
    grouped_for_display(outcomes).flat_map { |group| group[:items] }
  end

  def self.outcome_type_for(item)
    raw = if item.respond_to?(:outcome_type)
      item.outcome_type
    elsif item.is_a?(Hash)
      item["outcome_type"].presence || item[:outcome_type].presence || item["type"].presence || item[:type]
    end
    raw.to_s.presence || "quantitative"
  end

  def self.outcome_description_for(item)
    if item.respond_to?(:description)
      item.description.to_s
    elsif item.is_a?(Hash)
      (item["description"] || item[:description]).to_s
    else
      item.to_s
    end
  end

  def self.alphanumeric_sort_key(text)
    text.to_s.downcase.scan(/\d+|\D+/).map do |chunk|
      if chunk.match?(/\A\d+\z/)
        [0, chunk.to_i, chunk]
      else
        [1, chunk]
      end
    end
  end

  def type_label
    self.class.type_label(outcome_type)
  end

  def type_badge_class
    case outcome_type
    when "sentiment" then "bg-warning"
    when "activity_or_output" then "bg-secondary"
    else "bg-info"
    end
  end

  # Scopes
  scope :ordered, -> { order(:created_at) }

  # Instance methods
  def display_name
    description
  end

  # True if any of the "additional configuration" fields are set (progress report URL, who to ask filters).
  def has_additional_configuration?
    progress_report_url.present? ||
      management_relationship_filter.present? ||
      team_relationship_filter.present? ||
      consumer_assignment_filter.present?
  end

  def additional_configuration_badge_label
    has_additional_configuration? ? "Modify/View add'l config" : "Add add'l config"
  end

  # Extract content between quotes for qualitative outcomes
  # Returns the first quoted string found, or nil if none found
  def extract_quoted_content
    return nil if description.blank?

    # Match content between single or double quotes
    match = description.match(/["']([^"']+)["']/)
    match ? match[1] : nil
  end

  private

  def refresh_assignment_pg_search_document
    parent = assignment
    return if parent.blank?
    return if parent.destroyed? || !parent.persisted?

    parent.assignment_outcomes.reload
    parent.update_pg_search_document
  end
end
