# frozen_string_literal: true

class BlockPolicy < ApplicationPolicy
  def show?
    return false unless record&.document

    DocumentPolicy.new(pundit_user, record.document).show?
  end
end
