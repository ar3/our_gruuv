# frozen_string_literal: true

module Maintainable
  extend ActiveSupport::Concern

  included do
    has_one :object_maintainer, as: :maintainable, dependent: :destroy, inverse_of: :maintainable
  end

  def maintainer
    object_maintainer&.maintainer
  end

  def maintaining_teammates
    object_maintainer&.maintaining_teammates || []
  end

  # Back-compat alias used by older call sites / specs.
  def maintainers
    maintaining_teammates
  end

  def maintained_by?(teammate)
    return false if teammate.blank?

    object_maintainer&.includes_teammate?(teammate) || false
  end

  def maintainer_key
    ObjectMaintainer.maintainer_key_for(maintainer)
  end
end
