class Team < ApplicationRecord
  include HasProfileImage
  include PgSearch::Model

  TEAM_TYPES = %w[long_lived short_lived library_co_owners maap_maintainers].freeze
  TEAM_TYPE_LABELS = {
    "long_lived" => "Long-lived",
    "short_lived" => "Short-lived",
    "library_co_owners" => "Library co-owners",
    "maap_maintainers" => "MAAP Maintainers"
  }.freeze

  # Associations
  belongs_to :company, class_name: 'Organization'
  belongs_to :department, class_name: 'Department', optional: true
  has_many :team_members, dependent: :destroy
  has_many :company_teammates, through: :team_members
  has_many :people, through: :company_teammates, source: :person
  has_many :huddles, dependent: :destroy
  has_many :team_assignment_needs, dependent: :destroy
  has_many :needed_assignments, through: :team_assignment_needs, source: :assignment
  has_many :team_primary_outcomes, dependent: :destroy
  has_many :primary_assignment_outcomes, through: :team_primary_outcomes, source: :assignment_outcome
  has_many :third_party_object_associations, as: :associatable, dependent: :destroy
  has_one :team_asana_link, dependent: :destroy
  has_many :object_maintainerships, as: :maintainer, class_name: "ObjectMaintainer", dependent: :destroy
  has_many :document_links, as: :linkable, dependent: :destroy
  has_many :clarity_documents, through: :document_links, source: :document

  # Validations
  validates :name, presence: true
  validates :company, presence: true
  validates :team_type, presence: true, inclusion: { in: TEAM_TYPES }

  # Soft delete support
  scope :active, -> { where(deleted_at: nil) }
  scope :archived, -> { where.not(deleted_at: nil) }

  # Convenience scopes
  scope :ordered, -> { order(:name) }
  scope :for_company, ->(company) { where(company: company) }
  scope :long_lived, -> { where(team_type: "long_lived") }
  scope :short_lived, -> { where(team_type: "short_lived") }
  scope :operating, -> { where(team_type: %w[long_lived short_lived]) }
  scope :administrative, -> { where(team_type: %w[library_co_owners maap_maintainers]) }
  scope :library_co_owners, -> { where(team_type: "library_co_owners") }
  scope :maap_maintainers, -> { where(team_type: "maap_maintainers") }

  # pg_search configuration (archived teams are filtered out in GlobalSearchQuery)
  multisearchable against: [:name]

  # Instance methods
  def soft_delete!
    update!(deleted_at: Time.current)
  end

  def restore!
    update!(deleted_at: nil)
  end

  def archived?
    deleted_at.present?
  end

  def active?
    deleted_at.nil?
  end

  def display_name
    name
  end

  # Select / list label: unfurled department (or Company-wide) prefixes the team name.
  def display_name_with_department
    prefix = department&.display_name.presence || "Company-wide"
    "#{prefix} · #{name}"
  end

  def team_type_label
    TEAM_TYPE_LABELS[team_type] || team_type.to_s.humanize
  end

  def long_lived?
    team_type == "long_lived"
  end

  def short_lived?
    team_type == "short_lived"
  end

  def operating?
    long_lived? || short_lived?
  end

  def administrative?
    library_co_owners? || maap_maintainers?
  end

  def library_co_owners?
    team_type == "library_co_owners"
  end

  def maap_maintainers?
    team_type == "maap_maintainers"
  end

  # For URL generation (friendly URLs)
  def to_param
    "#{id}-#{name.parameterize}" if persisted?
  end

  # Huddle channel association methods (similar to kudos_channel on Organization)
  def huddle_channel_association
    third_party_object_associations.find_by(association_type: 'huddle_channel')
  end

  def huddle_channel
    huddle_channel_association&.third_party_object
  end

  def huddle_channel_id
    huddle_channel&.third_party_id
  end

  def huddle_channel_id=(channel_id)
    if channel_id.present?
      # Use company's third_party_objects since teams don't have their own
      channel = company.third_party_objects.slack_channels.find_by(third_party_id: channel_id)
      if channel
        # Remove existing association
        huddle_channel_association&.destroy

        # Create new association
        third_party_object_associations.create!(
          third_party_object: channel,
          association_type: 'huddle_channel'
        )
      end
    else
      huddle_channel_association&.destroy
    end
  end

  def slack_configuration
    company&.calculated_slack_config
  end

  def huddle_slack_configured?
    huddle_channel_id.present? && slack_configuration&.configured?
  end
end
