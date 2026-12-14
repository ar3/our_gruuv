# frozen_string_literal: true

module SeatsHealthHelper
  def seats_health_issue_badge_class(count)
    count.to_i.positive? ? "text-danger" : "text-success"
  end
end
