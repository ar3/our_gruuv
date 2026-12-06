# frozen_string_literal: true

class GoalLinkedWork < ApplicationRecord
  SOURCES = %w[asana slack jira].freeze
  OBJECT_TYPES = %w[task project epic].freeze

  belongs_to :goal
  belongs_to :linked_by, class_name: "CompanyTeammate", optional: true

  validates :source, presence: true, inclusion: { in: SOURCES }
  validates :object_type, presence: true, inclusion: { in: OBJECT_TYPES }
  validates :external_id, presence: true
  validates :title, presence: true
  validates :external_id, uniqueness: { scope: [:goal_id, :source, :object_type] }

  scope :ordered, -> { order(completed: :asc, due_on: :asc, title: :asc) }

  def asana?
    source == "asana"
  end

  def slack?
    source == "slack"
  end

  def jira?
    source == "jira"
  end

  def task?
    object_type == "task"
  end

  def project?
    object_type == "project"
  end

  def epic?
    object_type == "epic"
  end

  def status_label
    completed? ? "Done" : "Open"
  end

  def apply_snapshot!(snapshot)
    attrs = {
      title: snapshot[:title],
      url: snapshot[:url],
      assignee_name: snapshot[:assignee_name],
      due_on: snapshot[:due_on],
      completed: snapshot[:completed],
      parent_external_id: snapshot[:parent_external_id],
      last_synced_at: Time.current,
      last_sync_error: nil
    }
    attrs[:object_type] = snapshot[:object_type] if snapshot[:object_type].present?
    update!(attrs)
  end

  def mark_sync_error!(message)
    update!(last_sync_error: message, last_synced_at: Time.current)
  end
end
