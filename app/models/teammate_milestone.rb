class TeammateMilestone < ApplicationRecord
  include Notifiable

  RECIPIENT_DM_NOTIFICATION = 'milestone_recipient_dm'
  HALL_POST_NOTIFICATION = 'milestone_hall_post'
  HALL_THREAD_NOTIFICATION = 'milestone_hall_thread'

  # Associations
  belongs_to :company_teammate, class_name: 'CompanyTeammate', foreign_key: 'teammate_id'
  alias_method :teammate, :company_teammate
  alias_method :teammate=, :company_teammate=
  belongs_to :ability
  belongs_to :certifying_teammate, class_name: 'CompanyTeammate', optional: true
  belongs_to :published_by_teammate, class_name: 'CompanyTeammate', optional: true
  belongs_to :milestone_award, optional: true
  belongs_to :told_in_person_by_teammate, class_name: 'CompanyTeammate', optional: true
  has_one :observable_moment, as: :momentable, dependent: :destroy

  # Validations
  validates :company_teammate, presence: true
  validates :ability, presence: true
  validates :milestone_level, presence: true, 
            numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 5 }
  validates :certifying_teammate, presence: true
  validates :attained_at, presence: true
  validates :milestone_level, uniqueness: { scope: [:teammate_id, :ability_id], 
                                          message: 'has already been taken for this teammate and ability' }

  # Scopes
  scope :by_milestone_level, -> { order(:milestone_level) }
  scope :for_teammate, ->(company_teammate) { where(company_teammate: company_teammate) }
  scope :for_ability, ->(ability) { where(ability: ability) }
  scope :recent, -> { order(attained_at: :desc) }
  scope :published, -> { where.not(published_at: nil) }
  scope :public_profile_published, -> { where.not(public_profile_published_at: nil) }
  scope :unpublished, -> { where(published_at: nil) }
  # Legacy rows (no award) and released awards count; pending / require-cosign do not.
  scope :effective, lambda {
    left_joins(:milestone_award).where(
      <<~SQL.squish
        milestone_awards.id IS NULL
        OR (
          milestone_awards.cosigner_signed_at IS NOT NULL
          OR (
            milestone_awards.awarder_skipped_cosign_at IS NOT NULL
            AND milestone_awards.moderator_requires_cosign_at IS NULL
          )
        )
      SQL
    )
  }

  # The highest milestone a teammate holds for each ability; only these need announcing.
  scope :latest_per_ability, lambda {
    where(<<~SQL.squish)
      teammate_milestones.milestone_level = (
        SELECT MAX(tm_latest.milestone_level) FROM teammate_milestones tm_latest
        WHERE tm_latest.teammate_id = teammate_milestones.teammate_id
          AND tm_latest.ability_id = teammate_milestones.ability_id
      )
    SQL
  }

  # Not covered by any of the four announcement ways (DM, in person, OGO, Hall).
  scope :unannounced, lambda {
    announced_by_slack = Notification.successful
      .where(notifiable_type: 'TeammateMilestone', notification_type: [RECIPIENT_DM_NOTIFICATION, HALL_POST_NOTIFICATION])
      .select(:notifiable_id)
    announced_by_ogo = ObservableMoment
      .where(momentable_type: 'TeammateMilestone')
      .joins(:observations)
      .merge(Observation.published.not_journal.not_soft_deleted)
      .select(:momentable_id)

    where(told_in_person_at: nil)
      .where.not(id: announced_by_slack)
      .where.not(id: announced_by_ogo)
  }

  # Instance methods
  def recipient_dm_notification
    last_successful_notification(sub_type: RECIPIENT_DM_NOTIFICATION)
  end

  def hall_post_notification
    last_successful_notification(sub_type: HALL_POST_NOTIFICATION)
  end

  def told_in_person?
    told_in_person_at.present?
  end

  def announcing_observation
    return nil unless observable_moment

    observable_moment.observations.published.not_journal.not_soft_deleted.order(:published_at).first
  end

  def announced?
    recipient_dm_notification.present? || hall_post_notification.present? || told_in_person? || announcing_observation.present?
  end

  def latest_for_ability
    TeammateMilestone.where(teammate_id: teammate_id, ability_id: ability_id).order(milestone_level: :desc).first
  end

  def latest_for_ability?
    latest_for_ability&.id == id
  end

  def milestone_level_display
    "Milestone #{milestone_level}"
  end

  def attainment_display
    "#{ability.name} - #{milestone_level_display} (attained #{attained_at.strftime('%B %d, %Y')})"
  end

  def certifier_display
    certifying_teammate.person.display_name
  end

  def effective?
    return true if milestone_award.blank?

    milestone_award.effective?
  end

  def published?
    published_at.present?
  end

  def public_profile_published?
    public_profile_published_at.present?
  end

  def eligible_viewers
    viewers = []
    
    # Add the employee (receiver)
    viewers << {
      person: company_teammate.person,
      role: 'Employee (Milestone Recipient)'
    }
    
    # Add managers in the hierarchy
    managers = ManagerialHierarchyQuery.new(
      person: company_teammate.person,
      organization: company_teammate.organization
    ).call
    
    managers.each do |manager|
      viewers << {
        person: Person.find(manager[:person_id]),
        role: "Manager (Level #{manager[:level]})"
      }
    end
    
    # Add people with manage_employment permission in the organization
    employment_managers = company_teammate.organization.company_teammates
                                  .where(can_manage_employment: true, last_terminated_at: nil)
                                  .includes(:person)
    
    employment_managers.each do |manager_teammate|
      # Don't duplicate if already in managers list
      next if managers.any? { |m| m[:person_id] == manager_teammate.person_id }
      next if manager_teammate.person_id == company_teammate.person_id
      
      viewers << {
        person: manager_teammate.person,
        role: 'Has Manage Employment Permission'
      }
    end
    
    viewers.uniq { |v| v[:person].id }
  end
end
