class CompanyTeammate < ApplicationRecord
  self.table_name = 'teammates'

  belongs_to :person
  belongs_to :organization
  belongs_to :next_goal_position, class_name: 'Position', optional: true

  # Reverse associations
  has_many :mcp_access_tokens, foreign_key: :company_teammate_id, dependent: :destroy
  has_many :teammate_milestones, foreign_key: 'teammate_id', dependent: :nullify
  has_one :ability_milestone_calibration, foreign_key: 'teammate_id', dependent: :destroy
  has_many :assignment_check_ins, foreign_key: 'teammate_id', dependent: :nullify
  has_many :aspiration_check_ins, foreign_key: 'teammate_id', dependent: :nullify
  has_many :assignment_tenures, foreign_key: 'teammate_id', dependent: :nullify
  has_many :required_assignment_known_for_nows, foreign_key: :teammate_id, dependent: :destroy
  has_many :assignments, through: :assignment_tenures
  has_many :employment_tenures, foreign_key: 'teammate_id', dependent: :nullify
  has_many :job_description_acknowledgements, foreign_key: :company_teammate_id, dependent: :destroy
  has_many :position_check_ins, through: :employment_tenures
  has_many :observation_health_caches, class_name: "ObservationHealthCache", foreign_key: "teammate_id", dependent: :destroy
  has_many :observees, foreign_key: 'teammate_id', dependent: :destroy
  has_many :observations, through: :observees
  has_many :teammate_identities, foreign_key: 'teammate_id', dependent: :destroy
  has_many :name_aliases, class_name: "TeammateNameAlias", foreign_key: "teammate_id", dependent: :destroy,
                          inverse_of: :company_teammate
  has_one :one_on_one_link, foreign_key: 'teammate_id', dependent: :destroy
  has_many :talent_density_stances, foreign_key: :company_teammate_id, dependent: :destroy
  has_many :huddle_feedbacks, foreign_key: 'teammate_id', dependent: :nullify
  has_many :huddle_participants, foreign_key: 'teammate_id', dependent: :nullify
  has_many :assignment_survey_responses, foreign_key: :teammate_id, dependent: :destroy
  has_many :object_maintainerships, as: :maintainer, class_name: "ObjectMaintainer", dependent: :destroy
  has_many :object_maintainers_added, class_name: "ObjectMaintainer", foreign_key: :added_by_id, dependent: :nullify, inverse_of: :added_by
  has_many :team_members, foreign_key: :company_teammate_id, dependent: :destroy, inverse_of: :company_teammate
  has_many :teams, through: :team_members
  has_many :document_links, as: :linkable, dependent: :destroy
  has_many :clarity_documents, through: :document_links, source: :document

  has_many :prompts, foreign_key: 'company_teammate_id', dependent: :destroy
  has_many :og_consultations, as: :subject, dependent: :destroy
  has_many :notifications, as: :notifiable, dependent: nil

  def latest_teammate_growth_consultation
    og_consultations.for_kind(OgConsultation::KIND_TEAMMATE_GROWTH).latest_first.first
  end

  def position_change_eligibility_consultations_for(position)
    og_consultations
      .for_kind(OgConsultation::KIND_POSITION_CHANGE_ELIGIBILITY)
      .joins(:position_change_eligibility_result)
      .where(position_change_eligibility_results: { position_id: position.id })
      .latest_first
      .includes(:triggered_by_teammate, :position_change_eligibility_result)
  end

  def latest_position_change_eligibility_consultation_for(position)
    position_change_eligibility_consultations_for(position).first
  end

  # Kudos associations
  has_one :kudos_points_ledger, foreign_key: :company_teammate_id, dependent: :destroy
  has_many :kudos_transactions, foreign_key: :company_teammate_id, dependent: :destroy
  has_many :kudos_redemptions, foreign_key: :company_teammate_id, dependent: :destroy
  has_many :bank_awards_given, class_name: 'BankAwardTransaction', foreign_key: :company_teammate_banker_id, dependent: :nullify
  has_many :possible_observation_slack_searches_created,
           class_name: 'PossibleObservationSlackSearch',
           foreign_key: :creator_company_teammate_id,
           dependent: :destroy,
           inverse_of: :creator_company_teammate
  has_many :possible_observation_slack_searches_as_subject,
           class_name: 'PossibleObservationSlackSearch',
           foreign_key: :subject_company_teammate_id,
           dependent: :destroy,
           inverse_of: :subject_company_teammate
  has_many :slack_possible_observations_as_subject,
           class_name: 'SlackPossibleObservation',
           foreign_key: :subject_company_teammate_id,
           dependent: :destroy,
           inverse_of: :subject_company_teammate
  has_many :slack_pogo_auto_refresh_enrollments_as_runner,
           class_name: 'SlackPogoAutoRefreshEnrollment',
           foreign_key: :runner_company_teammate_id,
           dependent: :destroy,
           inverse_of: :runner_company_teammate
  has_many :slack_pogo_auto_refresh_enrollments_as_subject,
           class_name: 'SlackPogoAutoRefreshEnrollment',
           foreign_key: :subject_company_teammate_id,
           dependent: :destroy,
           inverse_of: :subject_company_teammate
  has_many :observations_created,
           class_name: 'Observation',
           foreign_key: :creator_company_teammate_id,
           dependent: :nullify,
           inverse_of: :creator_company_teammate

  has_many :possible_observation_consults_created,
           class_name: "PossibleObservationConsult",
           foreign_key: :creator_company_teammate_id,
           dependent: :destroy,
           inverse_of: :creator_company_teammate

  # Validations
  validates :person_id, uniqueness: { scope: :organization_id }
  validates :first_employed_at, presence: true, if: :employed?
  validates :last_terminated_at, comparison: { greater_than: :first_employed_at }, allow_nil: true
  validate :company_level_permissions
  validate :next_goal_position_belongs_to_same_company, if: -> { next_goal_position_id.present? }

  # Scopes
  scope :for_organization_hierarchy, ->(org) {
    base_scope =
      if org.company?
        where(organization: org.self_and_descendants)
      else
        where(organization: [org, org.parent].compact)
      end

    base_scope.includes(:organization)
  }
  scope :with_employment_management, -> { where(can_manage_employment: true) }
  scope :with_employment_creation, -> { where(can_create_employment: true) }
  scope :with_maap_management, -> { where(can_manage_maap: true) }
  scope :with_prompts_management, -> { where(can_manage_prompts: true) }
  scope :with_departments_and_teams_management, -> { where(can_manage_departments_and_teams: true) }
  scope :with_customize_company, -> { where(can_customize_company: true) }
  scope :with_kudos_management, -> { where(can_manage_kudos_rewards: true) }
  scope :with_billing_management, -> { where(can_manage_billing: true) }
  scope :with_clarity_library_management, -> { where(can_manage_clarity_library: true) }

  # Employment state scopes
  scope :followers, -> { where(first_employed_at: nil, last_terminated_at: nil) }
  scope :huddlers, -> { where(first_employed_at: nil, last_terminated_at: nil) }
  scope :employed, -> { where.not(first_employed_at: nil).where(last_terminated_at: nil) }
  scope :unassigned_employees, -> { where.not(first_employed_at: nil).where(last_terminated_at: nil) }
  scope :assigned_employees, -> { where.not(first_employed_at: nil).where(last_terminated_at: nil) }
  scope :terminated, -> { where.not(last_terminated_at: nil) }

  # Instance methods - permission accessors
  def can_manage_employment?
    self[:can_manage_employment] == true
  end

  def can_create_employment?
    self[:can_create_employment] == true
  end

  def can_manage_maap?
    self[:can_manage_maap] == true
  end

  def can_manage_prompts?
    self[:can_manage_prompts] == true
  end

  def can_manage_departments_and_teams?
    self[:can_manage_departments_and_teams] == true
  end

  def can_customize_company?
    self[:can_customize_company] == true
  end

  def can_manage_kudos_rewards?
    self[:can_manage_kudos_rewards] == true
  end

  def can_manage_billing?
    self[:can_manage_billing] == true
  end

  def can_manage_clarity_library?
    self[:can_manage_clarity_library] == true
  end

  def can_be_points_banker?
    can_manage_kudos_rewards?
  end

  # Kudos helper methods
  def kudos_ledger
    kudos_points_ledger || create_kudos_points_ledger(organization: organization)
  end

  # Employment state methods
  def huddler?
    follower? && has_huddle_participation?
  end

  def follower?
    first_employed_at.nil? && last_terminated_at.nil? && !has_huddle_participation?
  end

  def unassigned_employee?
    first_employed_at.present? && last_terminated_at.nil? && !has_active_employment_tenure?
  end

  def assigned_employee?
    first_employed_at.present? && last_terminated_at.nil? && has_active_employment_tenure?
  end

  def terminated?
    last_terminated_at.present?
  end

  def employed?
    first_employed_at.present? && last_terminated_at.nil?
  end

  def has_huddle_participation?
    company_id = organization.company? ? organization.id : organization.parent_id
    return false unless company_id

    person.huddle_participants.joins(huddle: :team)
          .where(teams: { company_id: company_id })
          .exists?
  end

  def has_active_employment_tenure?
    employment_tenures.active.exists?(company: organization)
  end

  def direct_department_ids
    employment_tenures.active
      .joins(position: :title)
      .where.not(titles: { department_id: nil })
      .distinct
      .pluck("titles.department_id")
  end

  # Departments this teammate belongs to directly, plus ancestor departments.
  def department_ids_with_ancestors
    Department.where(id: direct_department_ids).flat_map { |department| department.self_and_ancestors.map(&:id) }.uniq
  end

  def department_member_directly?(department)
    return false if department.blank?

    direct_department_ids.include?(department.id)
  end

  def department_member_indirectly?(department)
    return false if department.blank?
    return false if department_member_directly?(department)

    descendant_ids = department.descendants.map(&:id)
    (direct_department_ids & descendant_ids).any?
  end

  def department_member?(department)
    department_member_directly?(department) || department_member_indirectly?(department)
  end

  scope :directly_in_department, ->(department) {
    department_id = department.respond_to?(:id) ? department.id : department
    joins(employment_tenures: { position: :title })
      .where(employment_tenures: { ended_at: nil })
      .where(titles: { department_id: department_id })
      .distinct
  }

  scope :indirectly_in_department, ->(department) {
    record = department.is_a?(Department) ? department : Department.find_by(id: department)
    return none if record.blank?

    descendant_ids = record.descendants.map(&:id)
    return none if descendant_ids.empty?

    joins(employment_tenures: { position: :title })
      .where(employment_tenures: { ended_at: nil })
      .where(titles: { department_id: descendant_ids })
      .where.not(id: directly_in_department(record).select(:id))
      .distinct
  }

  scope :in_department, ->(department) {
    record = department.is_a?(Department) ? department : Department.find_by(id: department)
    return none if record.blank?

    ids = record.self_and_descendants.map(&:id)
    joins(employment_tenures: { position: :title })
      .where(employment_tenures: { ended_at: nil })
      .where(titles: { department_id: ids })
      .distinct
  }

  # TeammateIdentity helper methods
  def slack_identity
    teammate_identities.slack.first
  end

  def slack_user_id
    slack_identity&.uid
  end

  # Most recent successful Slack acknowledgement nudge anchored on this teammate.
  def last_delivered_acknowledgement_nudge
    notifications
      .check_in_acknowledgement_nudges
      .successful
      .where.not(message_id: nil)
      .order(created_at: :desc)
      .first
  end

  def has_slack_identity?
    teammate_identities.slack.exists?
  end

  def slack_search_identity
    teammate_identities.slack_search.first
  end

  def has_slack_search_identity?
    teammate_identities.slack_search.exists?
  end

  def asana_identity
    teammate_identities.asana.first
  end

  def asana_user_id
    asana_identity&.uid
  end

  def has_asana_identity?
    teammate_identities.asana.exists?
  end

  def google_meet_identity
    teammate_identities.google_meet.first
  end

  def has_google_meet_identity?
    teammate_identities.google_meet.exists?
  end

  def zoom_identity
    teammate_identities.zoom.first
  end

  def has_zoom_identity?
    teammate_identities.zoom.exists?
  end

  def jira_identity
    teammate_identities.jira.first
  end

  def jira_user_id
    jira_identity&.uid
  end

  def has_jira_identity?
    teammate_identities.jira.exists?
  end

  def linear_identity
    teammate_identities.linear.first
  end

  def linear_user_id
    linear_identity&.uid
  end

  def has_linear_identity?
    teammate_identities.linear.exists?
  end

  def identity_for(provider)
    teammate_identities.find_by(provider: provider.to_s)
  end

  def profile_image_url
    person.canonical_profile_image_url(teammate: self)
  end

  def to_s
    "(#{id}) #{person.display_name} @ #{organization.name}"
  end

  def can_manage_anything?
    can_manage_employment? && can_manage_maap?
  end

  def has_full_access?
    can_manage_employment? && can_manage_maap? && can_create_employment?
  end

  # Active employment tenure for this teammate's company
  def active_employment_tenure
    employment_tenures.active.where(company: organization).first
  end

  # Milestone-related methods
  def milestone_attainments
    teammate_milestones.by_milestone_level.includes(:ability)
  end

  def milestone_attainments_count
    teammate_milestones.count
  end

  def has_milestone_attainments?
    teammate_milestones.exists?
  end

  def highest_milestone_for_ability(ability)
    teammate_milestones.where(ability: ability).maximum(:milestone_level)
  end

  def has_milestone_for_ability?(ability, level)
    teammate_milestones.where(ability: ability, milestone_level: level).exists?
  end

  def add_milestone_attainment(ability, level, certified_by)
    teammate_milestones.create!(ability: ability, milestone_level: level, certifying_teammate: certified_by, attained_at: Date.current)
  end

  def remove_milestone_attainment(ability, level)
    teammate_milestones.where(ability: ability, milestone_level: level).destroy_all
  end

  # Assignment-related methods
  def active_assignment_tenures
    assignment_tenures
      .joins(:assignment)
      .where(ended_at: nil)
      .where('assignment_tenures.anticipated_energy_percentage > 0')
      .where(assignments: { company: organization })
  end

  def assignments_ready_for_finalization_count
    AssignmentCheckIn.joins(:assignment)
                     .where(company_teammate: self, assignments: { company: organization })
                     .ready_for_finalization
                     .count
  end

  def active_assignments
    assignments.joins(:assignment_tenures)
               .where(assignment_tenures: {
                 assignments: { company: organization },
                 ended_at: nil
               })
               .where('assignment_tenures.anticipated_energy_percentage > 0')
               .distinct
  end

  def has_direct_reports?
    EmploymentTenure.where(company: organization, manager_teammate: self, ended_at: nil)
                    .exists?
  end

  # Returns the teammate and all teammates who report to them (directly or indirectly) within the organization hierarchy.
  # Used for Check-ins Health view-only: show only self and reports when the user lacks manage_employment.
  def self.self_and_reporting_hierarchy(teammate, organization)
    return none unless teammate && organization

    company = organization.company? ? organization : (organization.root_company || organization)
    allowed_ids = for_organization_hierarchy(organization).pluck(:id)
    return none unless allowed_ids.include?(teammate.id)

    ids = [teammate.id]
    queue = [teammate]
    while queue.any?
      current = queue.shift
      direct_report_ids = EmploymentTenure
        .where(company: company, manager_teammate: current, ended_at: nil)
        .pluck(:teammate_id)
      direct_report_ids.each do |tid|
        next unless allowed_ids.include?(tid)
        next if ids.include?(tid)
        ids << tid
        queue << find(tid)
      end
    end
    where(id: ids)
  end

  def in_managerial_hierarchy_of?(other_teammate)
    return false unless other_teammate
    return false unless other_teammate.organization == organization

    company = organization
    visited = Set.new

    check_hierarchy = lambda do |teammate, visited_set|
      return false if visited_set.include?(teammate.id)
      visited_set.add(teammate.id)

      tenures = EmploymentTenure.where(company_teammate: teammate, company: company, ended_at: nil).includes(:manager_teammate)

      tenures.each do |tenure|
        manager_teammate = tenure.manager_teammate
        next unless manager_teammate

        return true if manager_teammate == self
        return true if check_hierarchy.call(manager_teammate, visited_set)
      end

      false
    end

    check_hierarchy.call(other_teammate, visited)
  end

  # Can open Add New Goals with Personal defaulted to +subject+ (self, manage employment, or manager).
  def can_create_personal_goals_for?(subject)
    return false unless subject.is_a?(CompanyTeammate)
    return true if id == subject.id
    return true if can_manage_employment?
    return true if in_managerial_hierarchy_of?(subject)

    false
  end

  def current_manager
    employment_tenures.active.first&.manager_teammate&.person
  end

  # Class methods for permission checking
  def self.can_manage_employment?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_manage_employment? || false
  end

  def self.can_create_employment?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_create_employment? || false
  end

  def self.can_manage_maap?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_manage_maap? || false
  end

  def self.can_manage_departments_and_teams?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_manage_departments_and_teams? || false
  end

  def self.can_customize_company?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_customize_company? || false
  end

  def self.can_manage_kudos_rewards?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_manage_kudos_rewards? || false
  end

  def self.can_manage_billing?(person, organization)
    return true if person.og_admin?
    access = find_by(person: person, organization: organization)
    access&.can_manage_billing? || false
  end

  def self.can_manage_employment_in_hierarchy?(person, organization)
    return true if person.og_admin?

    if organization.company?
      company_access = find_by(person: person, organization: organization)
      return company_access.can_manage_employment? if company_access

      descendant_access = where(organization: organization.descendants).find_by(person: person)
      descendant_access&.can_manage_employment? || false
    else
      current_access = find_by(person: person, organization: organization)
      parent_access = find_by(person: person, organization: organization.parent) if organization.parent

      current_access&.can_manage_employment? || parent_access&.can_manage_employment? || false
    end
  end

  def self.can_manage_maap_in_hierarchy?(person, organization)
    return true if person.og_admin?

    if organization.company?
      company_access = find_by(person: person, organization: organization)
      return company_access.can_manage_maap? if company_access

      descendant_access = where(organization: organization.descendants).find_by(person: person)
      descendant_access&.can_manage_maap? || false
    else
      current_access = find_by(person: person, organization: organization)
      parent_access = find_by(person: person, organization: organization.parent) if organization.parent

      current_access&.can_manage_maap? || parent_access&.can_manage_maap? || false
    end
  end

  def self.can_manage_prompts_in_hierarchy?(person, organization)
    return true if person.og_admin?

    if organization.company?
      company_access = find_by(person: person, organization: organization)
      return company_access.can_manage_prompts? if company_access

      descendant_access = where(organization: organization.descendants).find_by(person: person)
      descendant_access&.can_manage_prompts? || false
    else
      current_access = find_by(person: person, organization: organization)
      parent_access = find_by(person: person, organization: organization.parent) if organization.parent

      current_access&.can_manage_prompts? || parent_access&.can_manage_prompts? || false
    end
  end

  def self.can_create_employment_in_hierarchy?(person, organization)
    return true if person.og_admin?

    if organization.company?
      company_access = find_by(person: person, organization: organization)
      return company_access.can_create_employment? if company_access

      descendant_access = where(organization: organization.descendants).find_by(person: person)
      descendant_access&.can_create_employment? || false
    else
      current_access = find_by(person: person, organization: organization)
      parent_access = find_by(person: person, organization: organization.parent) if organization.parent

      current_access&.can_create_employment? || parent_access&.can_create_employment? || false
    end
  end

  def self.can_manage_departments_and_teams_in_hierarchy?(person, organization)
    return true if person.og_admin?

    if organization.company?
      company_access = find_by(person: person, organization: organization)
      return company_access.can_manage_departments_and_teams? if company_access

      descendant_access = where(organization: organization.descendants).find_by(person: person)
      descendant_access&.can_manage_departments_and_teams? || false
    else
      current_access = find_by(person: person, organization: organization)
      parent_access = find_by(person: person, organization: organization.parent) if organization.parent

      current_access&.can_manage_departments_and_teams? || parent_access&.can_manage_departments_and_teams? || false
    end
  end

  def self.can_customize_company_in_hierarchy?(person, organization)
    return true if person.og_admin?

    if organization.company?
      company_access = find_by(person: person, organization: organization)
      return company_access.can_customize_company? if company_access

      descendant_access = where(organization: organization.descendants).find_by(person: person)
      descendant_access&.can_customize_company? || false
    else
      current_access = find_by(person: person, organization: organization)
      parent_access = find_by(person: person, organization: organization.parent) if organization.parent

      current_access&.can_customize_company? || parent_access&.can_customize_company? || false
    end
  end

  private

  def company_level_permissions
    # Company teammates can have any combination of permissions
  end

  def next_goal_position_belongs_to_same_company
    company = organization.root_company || organization
    return if next_goal_position && Position.for_company(company).where(id: next_goal_position_id).exists?

    errors.add(:next_goal_position, 'must be a position in your company')
  end
end
