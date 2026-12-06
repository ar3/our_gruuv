# frozen_string_literal: true

class GoalLinkedWorkPolicy < ApplicationPolicy
  def new?
    create?
  end

  def asana?
    create?
  end

  def slack?
    create?
  end

  def jira?
    create?
  end

  def interest?
    create?
  end

  def create?
    can_edit_goal?
  end

  def destroy?
    can_edit_goal?
  end

  def refresh?
    can_edit_goal?
  end

  def refresh_all?
    can_edit_goal?
  end

  private

  def can_edit_goal?
    return false unless viewing_teammate
    return false unless record&.goal

    GoalPolicy.new(pundit_user, record.goal).update?
  end
end
