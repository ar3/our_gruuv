# frozen_string_literal: true

class Document < ApplicationRecord
  include PgSearch::Model

  has_paper_trail

  OWNER_TYPES = %w[CompanyTeammate Team Department Organization].freeze
  VIEWER_TYPES = OWNER_TYPES
  VIEWER_OWNER_ONLY_KEY = "owner_only"
  VIEWER_PUBLIC_KEY = "public"

  # Closed vocabulary: one primary kind per document. Announcement + training_record
  # are historical / dated and exempt from the future staleness meter.
  # At most 3 kinds per KIND_GROUPS row.
  KINDS = %w[
    faq_reference
    troubleshooting
    how_to
    policy_process
    playbook
    profile
    announcement
    training_record
    generic
  ].freeze

  KIND_LABELS = {
    "faq_reference" => "FAQ / Reference",
    "troubleshooting" => "Troubleshooting",
    "how_to" => "How-to / SOP",
    "policy_process" => "Policy / Process",
    "playbook" => "Playbook / Handbook",
    "profile" => "Profile",
    "announcement" => "Announcement",
    "training_record" => "Training record",
    "generic" => "Generic"
  }.freeze

  KIND_DESCRIPTIONS = {
    "faq_reference" => "Long-lived definitions, glossaries, matrices, question-answer combos, and data dictionaries.",
    "troubleshooting" => "Symptom → cause → fix → escalate. Indexed by symptom, not title.",
    "how_to" => "Single-actor numbered steps to complete one task (often UI-sensitive).",
    "policy_process" => "Rules and workflows that govern behavior; often with trigger, handoffs, decisions, and escalation.",
    "playbook" => "Judgment, guidance, and 'try this' styled doc (handbooks, cheat sheets, battlecards, etc).",
    "profile" => "Team charters, “working with me” docs, etc; that explain who we are and what we stand for as a team or person.",
    "announcement" => "Company, Department, or Team update, that is historical by design. Does not go 'stale'... but should link to/embed a different kind of doc for what stays true.",
    "training_record" => "Company, Department, or Team date-stamped session (deck/recording). Does not go 'stale'... but should link to/embed a different kind of doc for what stays true.",
    "generic" => "Honestly something like gDocs, Word, etc might be better for these types of docs."
  }.freeze

  # Display groups for the kind picker (order matters). Max 3 kinds each.
  # freshness_popover explains Healthy → Warning → Needs Attention (time vs reactions).
  KIND_GROUPS = [
    {
      key: "daily",
      title: "Used day to day",
      freshness_popover: "Document health moves Healthy → Warning → Needs Attention. " \
                        "Warning after 60 days and Needs Attention after 90 without an owner re-verify. " \
                        "Edits and positive reactions do not reset that clock — only explicit Re-verify does. " \
                        "Viewers can react on helpfulness and trustworthiness; " \
                        "3 negative reactions in a row (last 3, either axis) also drop health one level. " \
                        "It is a race between time and negative reactions.",
      kinds: %w[faq_reference troubleshooting how_to]
    },
    {
      key: "stable",
      title: "Change infrequently",
      freshness_popover: "Document health moves Healthy → Warning → Needs Attention. " \
                        "Warning after 6 months and Needs Attention after 9 without an owner re-verify. " \
                        "Edits and positive reactions do not reset that clock — only explicit Re-verify does. " \
                        "Viewers can react on helpfulness and trustworthiness; " \
                        "3 negative reactions in a row (last 3, either axis) also drop health one level. " \
                        "It is a race between time and negative reactions.",
      kinds: %w[policy_process playbook profile]
    },
    {
      key: "historical",
      title: "Dated",
      freshness_popover: "These documents are historical by design. Health moves to Warning after 1 year. " \
                        "Needs Attention only when viewers leave enough negative reactions " \
                        "(3 negative in a row in the last 3... either helpfulness or trustworthiness). " \
                        "Owner re-verify is not the main clock here. " \
                        "It is still a race between time (to Warning) and negative reactions (to Needs Attention).",
      kinds: %w[announcement training_record generic]
    }
  ].freeze

  # Dated kinds do not use owner re-verify the same way; calendar warning + reaction-driven attention.
  STALENESS_EXEMPT_KINDS = %w[announcement training_record generic].freeze

  FRESHNESS_STATUSES = %w[healthy warning needs_attention].freeze

  belongs_to :organization
  belongs_to :owner, polymorphic: true
  belongs_to :viewer, polymorphic: true, optional: true
  belongs_to :author_teammate, class_name: "CompanyTeammate", optional: true

  has_many :all_blocks, class_name: "Block", dependent: :restrict_with_exception, inverse_of: :document
  has_many :blocks, -> { kept.order(:position, :id) }, class_name: "Block", inverse_of: :document
  has_many :discarded_blocks, -> { discarded.order(:position, :id) }, class_name: "Block", inverse_of: :document
  has_many :document_drafts, dependent: :destroy, inverse_of: :document
  has_many :document_draft_adopt_outcomes, dependent: :destroy, inverse_of: :document
  has_many :document_links, dependent: :restrict_with_exception, inverse_of: :document
  has_many :clarity_album_documents, dependent: :destroy, inverse_of: :document
  has_many :clarity_albums, through: :clarity_album_documents
  has_many :document_reactions, dependent: :destroy, inverse_of: :document
  has_many :linked_assignments,
           through: :document_links,
           source: :linkable,
           source_type: "Assignment"
  has_many :linked_teams,
           through: :document_links,
           source: :linkable,
           source_type: "Team"
  has_many :linked_teammates,
           through: :document_links,
           source: :linkable,
           source_type: "CompanyTeammate"
  has_many :linked_abilities,
           through: :document_links,
           source: :linkable,
           source_type: "Ability"
  has_many :linked_goals,
           through: :document_links,
           source: :linkable,
           source_type: "Goal"
  has_many :linked_seats,
           through: :document_links,
           source: :linkable,
           source_type: "Seat"
  has_many :linked_titles,
           through: :document_links,
           source: :linkable,
           source_type: "Title"
  has_many :linked_aspirations,
           through: :document_links,
           source: :linkable,
           source_type: "Aspiration"
  has_many :linked_departments,
           through: :document_links,
           source: :linkable,
           source_type: "Department"

  accepts_nested_attributes_for :blocks, allow_destroy: false

  before_validation :normalize_owner_type
  before_validation :normalize_viewer_acl
  before_validation :normalize_source_identity
  before_validation :ensure_published_at
  before_validation :ensure_verified_at

  validates :title, presence: true
  validates :kind, presence: true, inclusion: { in: KINDS }
  validates :owner_type, presence: true, inclusion: { in: OWNER_TYPES }
  validates :owner, presence: true
  validates :viewer_type, inclusion: { in: VIEWER_TYPES }, allow_nil: true
  validate :owner_belongs_to_organization
  validate :viewer_belongs_to_organization
  validate :source_identity_unique_among_unarchived

  scope :for_organization, ->(organization) { where(organization: organization) }
  scope :ordered, -> { order(:title) }
  scope :unarchived, -> { where(deleted_at: nil) }
  scope :archived, -> { where.not(deleted_at: nil) }
  scope :with_dirty_drafts, -> {
    where(id: DocumentDraft.dirty_only.select(:document_id))
  }

  # Published-only search text. Draft snapshots stay out of the index.
  pg_search_scope :search_by_full_text,
    against: [:title],
    using: { tsearch: { prefix: true, any_word: true } }

  multisearchable against: [:searchable_content]

  def self.rebuild_pg_search_documents
    includes(:blocks, :clarity_albums, :document_links, :owner).find_each(&:update_pg_search_document)
  end

  def searchable_content
    [
      title,
      kind,
      Document.kind_label(kind),
      owner_display_name,
      blocks.map(&:to_markdown),
      clarity_albums.reject(&:archived?).map(&:name),
      searchable_linked_names
    ].flatten.compact.join(" ")
  end

  def searchable_linked_names
    document_links.includes(:linkable).filter_map { |link| linked_search_name(link.linkable) }
  end

  # Docs this teammate may read. Library / platform admins see every org doc.
  scope :viewable_by, ->(teammate) {
    if teammate.blank?
      none
    elsif teammate.person&.admin? || teammate.person&.og_admin? || teammate.can_manage_clarity_library?
      all
    else
      team_ids = teammate.team_ids.presence || [0]
      dept_ids = department_ids_for_teammate(teammate).presence || [0]
      where(
        <<~SQL.squish,
          viewer_public = TRUE
          OR (viewer_type = 'Organization' AND viewer_id = :org_id)
          OR (viewer_type = 'CompanyTeammate' AND viewer_id = :teammate_id)
          OR (viewer_type = 'Team' AND viewer_id IN (:team_ids))
          OR (viewer_type = 'Department' AND viewer_id IN (:dept_ids))
          OR (
            viewer_public = FALSE AND viewer_type IS NULL AND (
              (owner_type = 'CompanyTeammate' AND owner_id = :teammate_id)
              OR (owner_type = 'Team' AND owner_id IN (:team_ids))
              OR (owner_type = 'Department' AND owner_id IN (:dept_ids))
              OR (owner_type = 'Organization' AND owner_id = :org_id)
            )
          )
        SQL
        org_id: teammate.organization_id,
        teammate_id: teammate.id,
        team_ids: team_ids,
        dept_ids: dept_ids
      )
    end
  }

  # Docs the teammate can publish (owner person, member of owner team, or Clarity Library Admin).
  # Platform admins are handled by callers that already bypass via policy.
  scope :publishable_by, ->(teammate) {
    if teammate.blank?
      none
    elsif teammate.person&.admin? || teammate.person&.og_admin? || teammate.can_manage_clarity_library?
      all
    else
      team_ids = teammate.team_ids
      where(
        "(owner_type = ? AND owner_id = ?) OR (owner_type = ? AND owner_id IN (?))",
        "CompanyTeammate", teammate.id,
        "Team", team_ids.presence || [0]
      )
    end
  }

  attr_accessor :body
  attr_accessor :blocks_json
  attr_accessor :owner_key
  attr_accessor :viewer_key
  attr_accessor :assignment_ids_to_link

  after_initialize :hydrate_body_from_blocks, if: :persisted?
  after_save :sync_blocks_from_block_note
  after_save :sync_body_to_text_block
  after_save :ensure_rendered_html!
  after_save :sync_assignment_links

  def block_note_initial_content
    ClarityLibrary::BlockNote::Serialize.call(self)
  end

  def to_param
    "#{id}-#{title.to_s.parameterize}"
  end

  def archived?
    deleted_at.present?
  end

  def archive!
    update!(deleted_at: Time.current)
  end

  def unarchive!
    update!(deleted_at: nil)
  end

  def kind_label
    self.class.kind_label(kind)
  end

  def self.kind_label(kind)
    KIND_LABELS[kind.to_s] || kind.to_s.humanize
  end

  def kind_description
    self.class.kind_description(kind)
  end

  def self.kind_description(kind)
    KIND_DESCRIPTIONS[kind.to_s]
  end

  def staleness_exempt?
    STALENESS_EXEMPT_KINDS.include?(kind.to_s)
  end

  def freshness_result(as_of: Time.current)
    ClarityLibrary::FreshnessStatus.call(self, as_of: as_of)
  end

  def freshness_status(as_of: Time.current)
    freshness_result(as_of: as_of).status
  end

  def open_block_comment_count
    ClarityLibrary::BlockCommentCounts.call(all_blocks).values.sum
  end

  def reverify!
    update!(verified_at: Time.current)
  end

  def to_markdown
    lines = []
    lines << "# #{title}"
    lines << ""
    lines << "Kind: #{kind}"
    lines << "Owner: #{owner_display_name}"
    lines << ""
    blocks.each do |block|
      lines << "<!-- block:#{block.uuid} -->"
      lines << block.to_markdown
      lines << ""
    end
    lines.join("\n").strip
  end

  def owner_display_name
    case owner
    when CompanyTeammate
      owner.person&.display_name.presence || owner.person&.full_name.presence || "Teammate ##{owner.id}"
    when Team
      owner.display_name_with_department
    when Organization, Department
      owner.try(:display_name).presence || owner.try(:name).presence || "#{owner_type} ##{owner_id}"
    else
      "#{owner_type} ##{owner_id}"
    end
  end

  def owner_key_value
    return owner_key if owner_key.present?
    return nil unless owner_type.present? && owner_id.present?

    "#{owner_type}_#{owner_id}"
  end

  def assign_owner_from_key!(key)
    self.owner_key = key
    type, id = self.class.parse_owner_key(key)
    self.owner_type = type
    self.owner_id = id
  end

  def self.parse_owner_key(key)
    return [nil, nil] if key.blank?

    match = key.to_s.match(/\A(CompanyTeammate|Team|Department|Organization)_(\d+)\z/)
    return [nil, nil] unless match

    [match[1], match[2].to_i]
  end

  def owner_only_visibility?
    !viewer_public? && viewer_type.blank?
  end

  def publicly_viewable?
    viewer_public?
  end

  def viewer_key_value
    return viewer_key if viewer_key.present?
    return VIEWER_PUBLIC_KEY if viewer_public?
    return VIEWER_OWNER_ONLY_KEY if viewer_type.blank? || viewer_id.blank?

    "#{viewer_type}_#{viewer_id}"
  end

  def assign_viewer_from_key!(key)
    self.viewer_key = key
    apply_viewer_key!(key)
  end

  def viewer_display_name
    return "Everyone everywhere" if publicly_viewable?
    return "Owners only" if owner_only_visibility?

    case viewer
    when CompanyTeammate
      viewer.person&.display_name.presence || viewer.person&.full_name.presence || "Teammate ##{viewer.id}"
    when Team
      viewer.display_name_with_department
    when Department
      viewer.display_name
    when Organization
      "Everyone at #{viewer.display_name}"
    else
      "#{viewer_type} ##{viewer_id}"
    end
  end

  def viewable_by?(teammate)
    return true if publicly_viewable?
    return false if teammate.blank?
    return false unless teammate.organization_id == organization_id
    return true if teammate.person&.admin? || teammate.person&.og_admin? || teammate.can_manage_clarity_library?

    if owner_only_visibility?
      return owner_includes_teammate?(teammate)
    end

    case viewer
    when Organization
      viewer.id == organization_id
    when CompanyTeammate
      viewer.id == teammate.id
    when Team
      teammate.team_ids.include?(viewer.id)
    when Department
      teammate.department_member?(viewer)
    else
      false
    end
  end

  def viewer_includes_teammate?(teammate)
    return false if teammate.blank?
    return true if publicly_viewable?
    return owner_includes_teammate?(teammate) if owner_only_visibility?

    case viewer
    when Organization
      teammate.organization_id == viewer.id
    when CompanyTeammate
      viewer.id == teammate.id
    when Team
      teammate.team_ids.include?(viewer.id)
    when Department
      teammate.department_member?(viewer)
    else
      false
    end
  end

  def owner_includes_teammate?(teammate)
    return false if teammate.blank?

    case owner
    when CompanyTeammate
      owner.id == teammate.id
    when Team
      teammate.team_ids.include?(owner.id)
    when Department
      teammate.department_member?(owner)
    when Organization
      teammate.organization_id == owner.id
    else
      false
    end
  end

  def self.department_ids_for_teammate(teammate)
    return [] if teammate.blank?

    teammate.department_ids_with_ancestors
  end

  def self.normalize_source_system(value)
    value.to_s.strip.downcase.presence
  end

  def self.normalize_source_id(value)
    value.to_s.strip.presence
  end

  def self.normalize_source_url(value)
    value.to_s.strip.presence
  end

  def source_identity?
    source_system.present? && source_id.present?
  end

  def primary_text_block
    blocks.detect { |block| block.block_type == "text" } || blocks.first
  end

  def refresh_rendered_html!
    blocks.reload
    html = ClarityLibrary::BlockNote::RenderHtml.from_document(self)
    update_column(:rendered_html, html)
  end

  private

  def normalize_owner_type
    assign_owner_from_key!(owner_key) if owner_key.present?
  end

  def normalize_viewer_acl
    apply_viewer_key!(viewer_key) if viewer_key.present?
    if viewer_public?
      self.viewer_type = nil
      self.viewer_id = nil
    end
  end

  def apply_viewer_key!(key)
    case key.to_s
    when VIEWER_OWNER_ONLY_KEY, ""
      self.viewer_public = false
      self.viewer_type = nil
      self.viewer_id = nil
    when VIEWER_PUBLIC_KEY
      self.viewer_public = true
      self.viewer_type = nil
      self.viewer_id = nil
    else
      type, id = self.class.parse_owner_key(key)
      self.viewer_public = false
      self.viewer_type = type
      self.viewer_id = id
    end
  end

  def viewer_belongs_to_organization
    return if viewer.blank? || organization.blank?

    viewer_org_id = case viewer
                    when CompanyTeammate
                      viewer.organization_id
                    when Organization
                      viewer.id
                    when Department, Team
                      viewer.company_id
                    end

    return if viewer_org_id == organization_id

    errors.add(:viewer, "must belong to the same organization")
  end

  def ensure_published_at
    self.published_at ||= Time.current
  end

  def ensure_verified_at
    self.verified_at ||= published_at || Time.current
  end

  def normalize_source_identity
    self.source_system = self.class.normalize_source_system(source_system)
    self.source_id = self.class.normalize_source_id(source_id)
    self.source_url = self.class.normalize_source_url(source_url)
  end

  def source_identity_unique_among_unarchived
    return if archived?
    return unless source_identity?
    return if organization_id.blank?

    clash = self.class.unarchived.for_organization(organization)
                .where(source_system: source_system, source_id: source_id)
    clash = clash.where.not(id: id) if persisted?
    return unless clash.exists?

    errors.add(:source_id, "is already used by another unarchived document")
  end

  def owner_belongs_to_organization
    return if owner.blank? || organization.blank?

    owner_org_id = case owner
                   when CompanyTeammate
                     owner.organization_id
                   when Organization
                     owner.id
                   when Department, Team
                     owner.company_id
                   end

    return if owner_org_id == organization_id

    errors.add(:owner, "must belong to the same organization")
  end

  def hydrate_body_from_blocks
    return if body.present?

    self.body = primary_text_block&.content
  end

  def sync_blocks_from_block_note
    return if blocks_json.nil?

    ClarityLibrary::BlockNote::SyncBlocks.call(document: self, blocks_json: blocks_json)
  end

  # Prefer editor-exported HTML when present; otherwise build from stored blocks.
  def ensure_rendered_html!
    blocks.reload
    return if blocks.empty?
    return if rendered_html.to_s.strip.present?

    html = ClarityLibrary::BlockNote::RenderHtml.from_document(self)
    update_column(:rendered_html, html) if html.present?
  end

  def sync_body_to_text_block
    return if body.nil?
    return unless blocks_json.nil?

    block = primary_text_block
    if block
      block.update!(content: body) if block.content != body
    else
      blocks.create!(
        block_type: "text",
        position: 1,
        content: body,
        settings: {}
      )
    end
  end

  def sync_assignment_links
    return if assignment_ids_to_link.nil?

    desired_ids = Array(assignment_ids_to_link).map(&:presence).compact.map(&:to_i).uniq
    valid_ids = organization.assignments.where(id: desired_ids).pluck(:id)

    existing = document_links.where(linkable_type: "Assignment")
    existing.where.not(linkable_id: valid_ids).destroy_all

    existing_ids = document_links.where(linkable_type: "Assignment").pluck(:linkable_id)
    (valid_ids - existing_ids).each do |assignment_id|
      document_links.create!(linkable_type: "Assignment", linkable_id: assignment_id)
    end
  end

  private

  def linked_search_name(linkable)
    case linkable
    when Assignment
      linkable.title
    when Team, Ability, Aspiration
      linkable.name
    when CompanyTeammate
      linkable.person&.display_name.presence || linkable.person&.full_name
    when Goal
      linkable.title
    when Seat
      linkable.display_name
    when Title
      linkable.external_title
    when Department
      linkable.display_name
    end
  end
end
