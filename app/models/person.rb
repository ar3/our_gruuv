require 'set'

class Person < ApplicationRecord
  include PgSearch::Model

  # Associations
  has_many :person_identities, dependent: :destroy
  has_many :observations, foreign_key: :observer_id, dependent: :destroy
  has_many :page_visits, dependent: :destroy
  has_many :mcp_access_tokens, dependent: :destroy
  has_one :user_preference, dependent: :destroy

  has_many :company_teammates, class_name: 'CompanyTeammate', dependent: :destroy
  has_many :teammates, class_name: 'CompanyTeammate', foreign_key: 'person_id', dependent: :destroy
  has_many :addresses, dependent: :destroy

  # Associations through company_teammates
  has_many :huddle_participants, through: :company_teammates, source: :huddle_participants
  has_many :huddle_feedbacks, through: :company_teammates, source: :huddle_feedbacks
  has_many :employment_tenures, through: :company_teammates, source: :employment_tenures
  has_many :slack_identities, -> { where(provider: 'slack') }, through: :company_teammates, source: :teammate_identities

  # Callbacks
  before_validation :normalize_email
  before_validation :normalize_phone_number_format
  before_save :normalize_phone_number
  before_save :clear_phone_verified_at_if_phone_changed

  # Validations
  validates :unique_textable_phone_number, uniqueness: true, allow_blank: true
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP },
                    uniqueness: { case_sensitive: false }
  validates :gender_identity, inclusion: {
    in: %w[man woman non_binary genderqueer genderfluid agender two_spirit prefer_not_to_say other],
    allow_blank: true
  }
  validates :pronouns, inclusion: {
    in: %w[he/him she/her they/them he/they she/they other prefer_not_to_say],
    allow_blank: true
  }
  validate :ensure_valid_timezone

  # Case-insensitive email lookup and find-or-create (use downcased email to avoid duplicates)
  scope :by_email_insensitive, ->(email) { where('LOWER(email) = ?', email.to_s.downcase) }

  class << self
    def find_by_email_insensitive(email)
      return nil if email.blank?
      by_email_insensitive(email).first
    end

    def find_or_create_by_email!(email, **attrs, &block)
      return nil if email.blank?
      normalized = email.to_s.downcase
      person = find_by_email_insensitive(normalized)
      if person
        person
      else
        person = new(attrs.merge(email: normalized))
        yield person if block_given?
        person.save!
        person
      end
    end

    # Synthetic unique email for phone-verified people created without an email address
    # (e.g. public Feedback Request verification).
    def phone_placeholder_email_for(phone)
      digits = phone.to_s.gsub(/\D/, '')
      digits = SecureRandom.hex(6) if digits.blank?
      "phone.#{digits}@ourgruuv.phone"
    end
  end

  # Virtual attribute for full name - getter and setter methods
  def full_name
    parts = [preferred_name || first_name, middle_name, last_name, suffix].compact
    parts.join(' ')
  end

  def full_name=(value)
    @full_name = value
    parse_full_name
  end

  def casual_name
    return preferred_name if preferred_name.present?
    parts = [
      first_name,
      last_name.present? ? "#{last_name[0]}." : nil,
      suffix].compact
    parts.join(' ')
  end

  # Unique clearly-fake email used when freeing this person's address for a new hire.
  def archived_email_replacement
    local = email.to_s.split('@').first.presence || 'person'
    "#{local}-#{id}@ourgruuv.archived"
  end

  def phone_verified?
    unique_textable_phone_number.present? && phone_verified_at.present?
  end

  def mark_phone_verified!
    normalized = PhoneNumberNormalizer.call(unique_textable_phone_number)
    if normalized.present? && normalized != unique_textable_phone_number
      # Canonicalize legacy formats without the "phone changed → clear verification" callback.
      update_columns(
        unique_textable_phone_number: normalized,
        phone_verified_at: Time.current,
        updated_at: Time.current
      )
    else
      update!(phone_verified_at: Time.current)
    end
  end

  def self.find_by_textable_phone(phone)
    candidates = PhoneNumberNormalizer.lookup_candidates(phone)
    return nil if candidates.empty?

    find_by(unique_textable_phone_number: candidates)
  end

  # Instance methods
  def to_s
    preferred_first_then_last_display_name
  end

  def display_name
    preferred_first_then_last_display_name
  end

  def max_two_initials
    first_initial = preferred_name[0] if preferred_name.present?
    first_initial = first_name[0] if first_initial.nil? && first_name.present?
    last_initial = last_name[0] if last_name.present?
    last_initial = suffix[0] if last_initial.nil? && suffix.present?

    initials = "#{first_initial}#{last_initial}"
    initials
  end

  def last_first_display_name
    return "#{last_name}, #{first_name} (#{preferred_name})" if last_name.present? && first_name.present? && preferred_name.present? && preferred_name != first_name
    return "#{last_name}, #{first_name}" if last_name.present? && first_name.present?
    return "#{last_name}, #{preferred_name}" if last_name.present? && preferred_name.present?
    return "#{last_name}" if last_name.present?
    return "#{first_name}" if first_name.present?
    return "#{preferred_name}" if preferred_name.present?
    return "#{email}"
  end

  def government_first_then_last_display_name
    return "#{first_name} #{last_name_with_suffix} (#{preferred_name})" if last_name.present? && first_name.present? && preferred_name.present? && preferred_name != first_name
    return "#{first_name} #{last_name_with_suffix}" if last_name.present? && first_name.present?
    return "#{preferred_name} #{last_name_with_suffix}" if last_name.present? && preferred_name.present?
    return "#{last_name_with_suffix}" if last_name.present?
    return "#{first_name}" if first_name.present?
    return "#{preferred_name}" if preferred_name.present?
    return "#{email}"
  end

  def preferred_first_then_last_display_name
    return "#{preferred_name} #{last_name_with_suffix}" if last_name.present? && preferred_name.present?
    return "#{first_name} #{last_name_with_suffix}" if last_name.present? && first_name.present?
    return "#{last_name_with_suffix}" if last_name.present?
    return "#{preferred_name}" if preferred_name.present?
    return "#{first_name}" if first_name.present?
    return "#{email}"
  end

  def all_names_display_name
    [
      first_name,
      middle_name,
      (preferred_name.present? ? "(\"#{preferred_name}\")" : nil),
      last_name_with_suffix
    ].map { |part| part.to_s.strip }.reject(&:blank?).join(" ")
  end

  def last_name_with_suffix
    return "#{last_name} #{suffix}" if suffix.present?
    return "#{last_name}"
  end

  def google_profile_image_url
    person_identities
      .google
      .where.not(profile_image_url: [ nil, '' ])
      .order(updated_at: :desc)
      .pick(:profile_image_url)
  end

  # Canonical profile image resolver for consistent rendering across the app.
  # Priority:
  # 1) current teammate's Slack image (if teammate context is provided)
  # 2) latest Slack image across all teammates
  # 3) current teammate's latest non-Slack/non-Asana image (if teammate context is provided)
  # 4) latest non-Slack/non-Asana image across all identities
  # 5) nil (caller should render fallback initials/icon)
  def canonical_profile_image_url(teammate: nil)
    if teammate.present?
      teammate_slack_image_url = teammate.teammate_identities
        .slack
        .where.not(provider: 'asana')
        .where.not(profile_image_url: [ nil, '' ])
        .order(updated_at: :desc)
        .pick(:profile_image_url)
      return teammate_slack_image_url if teammate_slack_image_url.present?
    end

    global_slack_image_url = latest_slack_profile_image_url
    return global_slack_image_url if global_slack_image_url.present?

    if teammate.present?
      teammate_non_slack_image_url = teammate.teammate_identities
        .where.not(provider: [ 'slack', 'asana' ])
        .where.not(profile_image_url: [ nil, '' ])
        .order(updated_at: :desc)
        .pick(:profile_image_url)
      return teammate_non_slack_image_url if teammate_non_slack_image_url.present?
    end

    latest_non_slack_profile_image_url
  end

  # person_id => canonical_profile_image_url (no teammate) for many people, in two queries.
  def self.canonical_profile_image_urls_for(people)
    person_ids = Array(people).compact.map(&:id).uniq
    return {} if person_ids.empty?

    teammate_rows = TeammateIdentity
      .joins(:company_teammate)
      .where(teammates: { person_id: person_ids })
      .where.not(profile_image_url: [ nil, '' ])
      .pluck('teammates.person_id', :provider, :profile_image_url, :updated_at)
    person_rows = PersonIdentity
      .where(person_id: person_ids)
      .where.not(profile_image_url: [ nil, '' ])
      .pluck(:person_id, :profile_image_url, :updated_at)

    slack = Hash.new { |hash, key| hash[key] = [] }
    non_slack = Hash.new { |hash, key| hash[key] = [] }
    teammate_rows.each do |person_id, provider, url, updated_at|
      if provider == 'slack'
        slack[person_id] << [ url, updated_at ]
      elsif provider != 'asana'
        non_slack[person_id] << [ url, updated_at ]
      end
    end
    person_rows.each { |person_id, url, updated_at| non_slack[person_id] << [ url, updated_at ] }

    person_ids.each_with_object({}) do |person_id, urls|
      candidates = slack[person_id].presence || non_slack[person_id]
      urls[person_id] = candidates.max_by(&:last)&.first
    end
  end

  def latest_profile_image_url
    latest_slack_profile_image_url || latest_non_slack_profile_image_url
  end

  def latest_slack_profile_image_url
    slack_candidates = []

    company_teammates.includes(:teammate_identities).find_each do |teammate|
      teammate.teammate_identities.slack.where.not(profile_image_url: [ nil, '' ]).find_each do |identity|
        slack_candidates << { url: identity.profile_image_url, updated_at: identity.updated_at }
      end
    end

    return nil if slack_candidates.empty?
    slack_candidates.max_by { |i| i[:updated_at] }[:url]
  end

  def latest_non_slack_profile_image_url
    all_identities = []

    person_identities.where.not(profile_image_url: [ nil, '' ]).find_each do |identity|
      all_identities << { url: identity.profile_image_url, updated_at: identity.updated_at }
    end

    company_teammates.includes(:teammate_identities).find_each do |teammate|
      teammate.teammate_identities.where.not(provider: [ 'slack', 'asana' ]).where.not(profile_image_url: [ nil, '' ]).find_each do |identity|
        all_identities << { url: identity.profile_image_url, updated_at: identity.updated_at }
      end
    end

    return nil if all_identities.empty?
    all_identities.max_by { |i| i[:updated_at] }[:url]
  end

  def timezone_or_default
    timezone.present? ? timezone : 'Eastern Time (US & Canada)'
  end

  def safe_timezone=(value)
    if value.blank?
      self.timezone = nil
    elsif ActiveSupport::TimeZone.all.map(&:name).include?(value)
      self.timezone = value
    else
      Rails.logger.warn "Invalid timezone attempted: #{value}, setting to Eastern Time"
      self.timezone = 'Eastern Time (US & Canada)'
    end
  end

  # Admin methods
  def admin?
    og_admin?
  end

  # Company context methods
  def available_companies
    Organization.joins(:company_teammates)
                .where(teammates: { person_id: id, last_terminated_at: nil })
                .order(:name)
  end

  def available_organizations
    available_companies
  end

  def followable_organizations
    followable_companies
  end

  def active_employees
    company_teammates.where(last_terminated_at: nil)
  end

  def active_teammates
    company_teammates.where(last_terminated_at: nil)
  end

  def active_teammate_of?(organization)
    return false if organization.blank?

    if company_teammates.loaded?
      company_teammates.any? { |t| t.organization_id == organization.id && t.last_terminated_at.nil? }
    else
      active_teammates.exists?(organization_id: organization.id)
    end
  end

  def all_companies
    Organization.order(:name)
  end

  def followable_companies
    Organization.joins("LEFT JOIN assignments ON assignments.company_id = organizations.id")
                .joins("LEFT JOIN abilities ON abilities.company_id = organizations.id")
                .joins("LEFT JOIN positions ON positions.title_id IN (SELECT id FROM titles WHERE company_id = organizations.id)")
                .where("assignments.id IS NOT NULL OR abilities.id IS NOT NULL OR positions.id IS NOT NULL")
                .distinct
                .order(:name)
  end

  def can_follow_company?(company)
    has_content = company.assignments.exists? ||
                  company.abilities.exists? ||
                  company.positions.exists?

    not_already_employee = !company_teammates.exists?(organization: company)

    has_content && not_already_employee
  end

  def last_huddle
    Huddle.joins(huddle_participants: :company_teammate)
          .where(teammates: { person_id: id })
          .recent
          .first
  end

  def last_huddle_company
    last_huddle&.team&.company
  end

  def last_huddle_team
    last_huddle&.team
  end

  # Employment tenure checking methods
  def active_employment_tenure_in?(company)
    teammate = company_teammates.find_by(organization: company)
    teammate&.employment_tenures&.active&.where(company: company)&.exists? || false
  end

  def employment_status_text_for(company)
    teammate = company_teammates.find_by(organization: company)
    return "Never been employed at #{company.display_name}" unless teammate

    tenures = teammate.employment_tenures.where(company: company).order(started_at: :desc)

    if tenures.empty?
      "Never been employed at #{company.display_name}"
    elsif active_employment_tenure_in?(company)
      current_tenure = tenures.active.first
      "#{current_tenure.position.display_name}"
    else
      last_tenure = tenures.first
      "Last employed #{time_ago_in_words(last_tenure.ended_at)} as a #{last_tenure.position.display_name}"
    end
  end

  def active_employment_tenure_for(company)
    company_teammates.find_by(organization: company)&.active_employment_tenure
  end

  # Huddle participation methods
  def huddle_team_stats
    huddle_participants.joins(:huddle)
                       .includes(huddle: :team)
                       .group_by { |p| p.huddle.team }
  end

  def total_huddle_participations
    huddle_participants.count
  end

  def total_huddle_teams
    huddle_participants.joins(:huddle).distinct.count(:team_id)
  end

  def total_feedback_given
    huddle_feedbacks.count
  end

  def has_huddle_participation?
    huddle_participants.exists?
  end

  def has_given_feedback_for_huddle?(huddle)
    huddle_feedbacks.where(huddle: huddle).exists?
  end

  def huddle_stats_for_team(team)
    team_participations = huddle_participants.joins(:huddle).where(huddles: { team: team })

    total_huddles_held = team.huddles.count
    participations_count = team_participations.count
    feedback_count = huddle_feedbacks.joins(:huddle).where(huddles: { team: team }).count

    ratings = huddle_feedbacks.joins(:huddle)
                              .where(huddles: { team: team })
                              .pluck(:informed_rating, :connected_rating, :goals_rating, :valuable_rating)

    average_rating = if ratings.any?
      total_ratings = ratings.flatten.sum
      (total_ratings.to_f / ratings.flatten.count).round(1)
    else
      0
    end

    {
      total_huddles_held: total_huddles_held,
      participations_count: participations_count,
      participation_percentage: total_huddles_held > 0 ? ((participations_count.to_f / total_huddles_held) * 100).round(1) : 0,
      feedback_count: feedback_count,
      average_rating: average_rating
    }
  end

  # Identity methods
  def google_identity
    person_identities.google.first
  end

  def email_identity
    person_identities.email.first
  end

  def has_google_identity?
    person_identities.google.exists?
  end

  def has_email_identity?
    person_identities.email.exists?
  end

  def find_or_create_email_identity
    person_identities.email.find_or_create_by!(email: email) do |identity|
      identity.uid = email
    end
  end

  def has_multiple_google_accounts?
    person_identities.google.count > 1
  end

  def primary_google_identity
    person_identities.google.first
  end

  def all_google_emails
    person_identities.google.pluck(:email)
  end

  # True when at least one Google identity exists and none of its emails match people.email.
  # Login still works via Google uid; mismatch is allowed (e.g. work contact vs personal Google).
  def google_identity_email_mismatch?
    google_emails = all_google_emails.map { |e| e.to_s.downcase }.reject(&:blank?).uniq
    return false if google_emails.empty?

    google_emails.exclude?(email.to_s.downcase)
  end

  def can_disconnect_identity?(identity)
    return false if identity.email?
    return false if identity.google? && person_identities.google.count == 1
    true
  end

  # Active employment tenure convenience methods (active_employment_tenure_for defined above)

  private

  def normalize_email
    self.email = email.to_s.downcase if email.present?
  end

  def normalize_phone_number
    self.unique_textable_phone_number = nil if unique_textable_phone_number.blank?
  end

  def normalize_phone_number_format
    return if unique_textable_phone_number.blank?

    self.unique_textable_phone_number = PhoneNumberNormalizer.call(unique_textable_phone_number)
  end

  def clear_phone_verified_at_if_phone_changed
    return if new_record?
    return unless will_save_change_to_unique_textable_phone_number?

    self.phone_verified_at = nil
  end

  def ensure_valid_timezone
    return if timezone.blank?

    unless TimezoneService.valid_timezone?(timezone)
      self.timezone = TimezoneService::DEFAULT_TIMEZONE
    end
  end

  def parse_full_name
    return unless @full_name.present?

    name_parts = FullNameParser.new(@full_name)

    self.first_name = name_parts.first_name
    self.middle_name = name_parts.middle_name
    self.last_name = name_parts.last_name
    self.suffix = name_parts.suffix
  end

  # pg_search configuration
  pg_search_scope :search_by_full_text,
    against: {
      first_name: 'A',
      last_name: 'A',
      middle_name: 'B',
      preferred_name: 'A',
      suffix: 'B',
      email: 'C',
      unique_textable_phone_number: 'C'
    },
    using: {
      tsearch: { prefix: true, any_word: true }
    }

  multisearchable against: [:first_name, :last_name, :middle_name, :preferred_name, :suffix, :email, :unique_textable_phone_number],
    associated_against: {
      slack_identities: [:name]
    }
end
