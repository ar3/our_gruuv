# frozen_string_literal: true

class ObjectMaintainer < ApplicationRecord
  MAINTAINABLE_TYPES = %w[Assignment Position Ability].freeze
  MAINTAINER_TYPES = %w[CompanyTeammate Team Department].freeze

  belongs_to :maintainable, polymorphic: true
  belongs_to :maintainer, polymorphic: true
  belongs_to :added_by, class_name: "CompanyTeammate", optional: true

  validates :maintainable_type, inclusion: { in: MAINTAINABLE_TYPES }
  validates :maintainer_type, inclusion: { in: MAINTAINER_TYPES }
  validates :maintainable_id, uniqueness: { scope: :maintainable_type }
  validate :maintainer_belongs_to_maintainable_organization

  scope :for_assignments, -> { where(maintainable_type: "Assignment") }
  scope :for_positions, -> { where(maintainable_type: "Position") }
  scope :for_abilities, -> { where(maintainable_type: "Ability") }

  def includes_teammate?(teammate)
    return false if teammate.blank? || maintainer.blank?

    case maintainer
    when CompanyTeammate
      maintainer.id == teammate.id
    when Team
      maintainer.company_teammates.exists?(id: teammate.id)
    when Department
      self.class.teammate_in_department?(teammate, maintainer)
    else
      false
    end
  end

  def maintaining_teammates
    case maintainer
    when CompanyTeammate
      [ maintainer ]
    when Team
      maintainer.company_teammates.includes(:person).to_a
    when Department
      self.class.teammates_in_department(maintainer)
    else
      []
    end
  end

  def maintainer_display_name
    case maintainer
    when CompanyTeammate
      maintainer.person&.display_name.presence || "Teammate ##{maintainer.id}"
    when Team
      maintainer.display_name_with_department
    when Department
      maintainer.display_name
    else
      "#{maintainer_type} ##{maintainer_id}"
    end
  end

  def self.maintainer_key_for(record)
    return nil if record.blank?

    "#{record.class.name}_#{record.id}"
  end

  def self.parse_maintainer_key(key)
    return [ nil, nil ] if key.blank?

    match = key.to_s.match(/\A(CompanyTeammate|Team|Department)_(\d+)\z/)
    return [ nil, nil ] unless match

    [ match[1], match[2].to_i ]
  end

  def self.maintained_assignment_ids_for(teammate)
    return [] if teammate.blank?

    team_ids = teammate.team_ids
    department_id = department_id_for_teammate(teammate)

    ids = for_assignments.where(maintainer_type: "CompanyTeammate", maintainer_id: teammate.id).pluck(:maintainable_id)
    ids.concat(for_assignments.where(maintainer_type: "Team", maintainer_id: team_ids).pluck(:maintainable_id)) if team_ids.any?
    if department_id.present?
      ids.concat(for_assignments.where(maintainer_type: "Department", maintainer_id: department_id).pluck(:maintainable_id))
    end
    ids.uniq
  end

  def self.covers_teammate_as_ability_maintainer?(teammate)
    return false if teammate.blank?

    team_ids = teammate.team_ids
    department_id = department_id_for_teammate(teammate)

    scope = for_abilities
    return true if scope.exists?(maintainer_type: "CompanyTeammate", maintainer_id: teammate.id)
    return true if team_ids.any? && scope.exists?(maintainer_type: "Team", maintainer_id: team_ids)
    return true if department_id.present? && scope.exists?(maintainer_type: "Department", maintainer_id: department_id)

    false
  end

  def self.department_id_for_teammate(teammate)
    tenure = teammate.active_employment_tenure
    tenure&.position&.title&.department_id
  end

  def self.teammate_in_department?(teammate, department)
    return false if teammate.blank? || department.blank?

    department_id_for_teammate(teammate) == department.id
  end

  def self.teammates_in_department(department)
    return CompanyTeammate.none if department.blank?

    CompanyTeammate.employed
      .where(organization_id: department.company_id)
      .joins(employment_tenures: { position: :title })
      .merge(EmploymentTenure.active)
      .where(titles: { department_id: department.id })
      .includes(:person)
      .distinct
      .to_a
  end

  private

  def maintainer_belongs_to_maintainable_organization
    return if maintainer.blank? || maintainable.blank?

    org_id = maintainable_organization_id
    return if org_id.blank?

    maintainer_org_id =
      case maintainer
      when CompanyTeammate
        maintainer.organization_id
      when Team, Department
        maintainer.company_id
      end

    return if maintainer_org_id == org_id

    errors.add(:maintainer, "must belong to the same organization as the maintainable object")
  end

  def maintainable_organization_id
    ObjectMaintainers::MaintainableOrganization.resolve(maintainable)&.id
  end
end
