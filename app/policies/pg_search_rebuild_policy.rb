# frozen_string_literal: true

class PgSearchRebuildPolicy < ApplicationPolicy
  def create?
    admin_bypass?
  end
end
