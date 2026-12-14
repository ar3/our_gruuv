class Assignment < ApplicationRecord
  include PgSearch::Model
  include ModelSemanticVersionable
  include Maintainable
  
  # Associations
  belongs_to :company, class_name: 'Organization'
  belongs_to :department, optional: true
  has_many :assignment_outcomes, dependent: :destroy
  has_many :position_assignments, dependent: :destroy
  has_many :positions, through: :position_assignments
  has_many :assignment_tenures, dependent: :destroy
  has_many :assignment_abilities, dependent: :destroy
  has_many :abilities, through: :assignment_abilities
  has_many :observation_ratings, as: :rateable, dependent: :destroy
  has_many :observations, through: :observation_ratings
  has_many :comments, as: :commentable, dependent: :destroy
  has_one :published_external_reference, -> { where(reference_type: 'published') }, 
          class_name: 'ExternalReference', as: :referable, dependent: :destroy
  has_one :draft_external_reference, -> { where(reference_type: 'draft') }, 
          class_name: 'ExternalReference', as: :referable, dependent: :destroy
  has_many :supplier_supply_relationships, class_name: 'AssignmentSupplyRelationship', foreign_key: 'supplier_assignment_id', dependent: :destroy
  has_many :consumer_supply_relationships, class_name: 'AssignmentSupplyRelationship', foreign_key: 'consumer_assignment_id', dependent: :destroy
  has_many :consumer_assignments, through: :supplier_supply_relationships, source: :consumer_assignment
  has_many :supplier_assignments, through: :consumer_supply_relationships, source: :supplier_assignment
  has_many :assignment_flow_memberships, dependent: :destroy
  has_many :assignment_flows, through: :assignment_flow_memberships
  has_many :assignment_survey_responses, dependent: :restrict_with_error
  has_one :expectation_alignment_score_cache,
          class_name: "AssignmentExpectationAlignmentScore",
          dependent: :destroy
  has_many :team_assignment_needs, dependent: :destroy
  has_many :teams_needing_assignment, through: :team_assignment_needs, source: :team

  has_many :goal_associations, as: :associable, dependent: :destroy
  has_many :goals, through: :goal_associations

  has_many :og_consultations, as: :subject, dependent: :destroy
  has_many :maap_proposals, as: :proposable, dependent: :destroy
  has_many :document_links, as: :linkable, dependent: :destroy
  has_many :clarity_documents, through: :document_links, source: :document

  # Clarity kind used for Assignment handbook content (label: "Playbook / Handbook").
  HANDBOOK_DOCUMENT_KINDS = %w[playbook].freeze

  def latest_assignment_clarity_consultation
    og_consultations.for_kind(OgConsultation::KIND_ASSIGNMENT_CLARITY).latest_first.first
  end

  # Linked unarchived Playbook/Handbook Clarity docs (blobs still exist until later phases).
  def handbook_clarity_documents
    if clarity_documents.loaded?
      clarity_documents
        .select { |document| document.deleted_at.nil? && HANDBOOK_DOCUMENT_KINDS.include?(document.kind) }
        .sort_by { |document| document.title.to_s.downcase }
    else
      clarity_documents.unarchived.where(kind: HANDBOOK_DOCUMENT_KINDS).ordered
    end
  end

  # Validations
  validates :title, presence: true, uniqueness: { scope: :company_id }
  validates :tagline, presence: true
  validates :company, presence: true
  validate :department_must_belong_to_company
  
  # Virtual attribute for outcomes textarea
  attr_accessor :outcomes_textarea
  
  # Scopes
  scope :unarchived, -> { where(deleted_at: nil) }
  scope :archived, -> { where.not(deleted_at: nil) }
  scope :ordered, -> { order(:title) }
  scope :for_company, ->(company) { where(company_id: company.is_a?(Integer) ? company : company.id) }
  scope :for_department, ->(department) { where(department: department) }

  # Archive (soft delete) – block if position_assignments or active assignment_tenures exist
  def archived?
    deleted_at.present?
  end

  def archive!(closed_by_teammate: nil)
    transaction do
      update!(deleted_at: Time.current)
      AssignmentCheckIn.where(assignment_id: id).open.find_each do |check_in|
        check_in.system_close_due_to_assignment_archive!(closed_by_teammate: closed_by_teammate)
      end
    end
  end

  def restore!
    update!(deleted_at: nil)
  end

  def archivable?
    position_assignments.empty? && assignment_tenures.active.empty?
  end

  # Finder method that handles both id and id-name formats
  def self.find_by_param(param)
    # If param is just a number, use it as id
    return find(param) if param.to_s.match?(/\A\d+\z/)
    
    # Otherwise, extract id from id-name format
    id = param.to_s.split('-').first
    find(id)
  end
  
  # Instance methods
  def display_name
    "#{title} v#{semantic_version}"
  end
  
  def to_s
    hierarchy = [company&.name].compact
    hierarchy += department_ancestry_names if department.present?
    hierarchy << display_name
    hierarchy.join(' > ')
  end

  def name
    title
  end

  def to_param
    "#{id}-#{title.parameterize}"
  end
  
  def company_name
    company&.display_name
  end

  # Calculate number of changes based on PaperTrail versions
  def changes_count
    # PaperTrail creates a version on create and on each update
    # Subtract 1 to get the number of changes (not counting the initial creation)
    [versions.count - 1, 0].max
  end

  # Ability-related methods
  def required_abilities
    assignment_abilities.by_milestone_level.includes(:ability)
  end

  def required_abilities_count
    assignment_abilities.count
  end

  def has_ability_requirements?
    assignment_abilities.exists?
  end

  def highest_milestone_for_ability(ability)
    assignment_abilities.where(ability: ability).maximum(:milestone_level)
  end

  def add_ability_requirement(ability, milestone_level)
    assignment_abilities.create!(ability: ability, milestone_level: milestone_level)
  end

  def remove_ability_requirement(ability)
    assignment_abilities.where(ability: ability).destroy_all
  end

  # Outcomes convenience method
  def outcomes
    assignment_outcomes.ordered
  end

  # Titles (external_title) of positions that have this assignment as a required assignment
  def required_by_position_titles
    required_by_titles.map(&:external_title).sort
  end

  # Title records for positions that have this assignment as a required assignment (for linking)
  def required_by_titles
    position_assignments
      .required
      .includes(position: :title)
      .map { |pa| pa.position.title }
      .uniq
  end


  
  # External reference convenience methods
  def published_url
    published_external_reference&.url
  end
  
  def draft_url
    draft_external_reference&.url
  end
  
  def create_outcomes_from_textarea(text)
    processor = AssignmentOutcomesProcessor.new(self, text)
    processor.process
  end

  # Serialized bundle of outcomes for PaperTrail (+object_changes+) — see "bundle child changes on parent version".
  def computed_outcomes_audit_snapshot
    reload
    lines = assignment_outcomes.order(:id).map do |o|
      "[#{o.outcome_type}] #{o.description.to_s.truncate(500, omission: '…')}"
    end
    lines.any? ? lines.join("\n") : "(no outcomes)"
  end

  # Persists the bundle text without creating a version (e.g. factories, scripts).
  def refresh_outcomes_audit_snapshot_column!
    update_column(:outcomes_audit_snapshot, computed_outcomes_audit_snapshot)
  end

  # Creates an Assignment PaperTrail version when outcomes change without other assignment column edits.
  # Stores the outcomes bundle on +outcomes_audit_snapshot+ so +object_changes+ lists it like a normal attribute.
  # Merges snapshot/context into PaperTrail request controller_info (version +meta+).
  def record_version_for_outcome_changes!(change_context: 'Outcomes changed')
    snapshot = computed_outcomes_audit_snapshot

    ci = PaperTrail.request.controller_info || {}
    PaperTrail.request.controller_info = ci.merge(
      outcomes_snapshot: snapshot,
      outcomes_change_context: change_context
    )

    update!(
      outcomes_audit_snapshot: snapshot,
      semantic_version: next_patch_version
    )
  end
  
  # pg_search configuration
  # Multisearch store content comes from {#searchable_text} (includes outcomes).
  # Override rebuild so we do not use the default SQL rebuild (which only
  # concatenates :against columns and would omit association text).
  pg_search_scope :search_by_full_text,
    against: {
      title: 'A',
      tagline: 'B'
    },
    associated_against: {
      assignment_outcomes: [:description]
    },
    using: {
      tsearch: { prefix: true, any_word: true }
    }

  # Multisearch content comes from {#searchable_text} (outcomes + linked handbook docs).
  # Blob columns stay in DB but are no longer indexed (Phase 5 hide).
  multisearchable against: [:title, :tagline]

  def self.rebuild_pg_search_documents
    find_each { |assignment| assignment.update_pg_search_document }
  end

  def searchable_text
    [
      title,
      tagline,
      assignment_outcomes.map { |outcome| outcome.description.to_s }.join(" "),
      handbook_clarity_search_text
    ].compact.join(" ")
  end

  def handbook_clarity_search_text
    docs = handbook_clarity_documents
    docs = docs.includes(:blocks) if docs.respond_to?(:includes)
    Array(docs).map do |document|
      [
        document.title,
        Document.kind_label(document.kind),
        document.blocks.map(&:to_markdown)
      ].flatten.compact.join(" ")
    end.join(" ")
  end

  # True when this assignment is marked required on the teammate's active position in +organization+.
  def required_on_position_for_teammate?(teammate, organization)
    active = teammate.employment_tenures.active.find_by(company: organization)
    return false unless active&.position

    active.position.required_assignments.pluck(:assignment_id).include?(id)
  end
  
  private
  
  def department_ancestry_names
    return [] unless department
    node = department
    path = []
    while node
      path.unshift(node.name)
      node = node.parent_department
    end
    path
  end

  def department_must_belong_to_company
    return unless department.present?
    
    if department.company_id != company_id
      errors.add(:department, 'must belong to the same company')
    end
  end
end
