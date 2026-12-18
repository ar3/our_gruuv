# frozen_string_literal: true

module MilestoneAnnouncements
  class MarkToldInPersonService
    def self.call(...) = new(...).call

    def initialize(teammate_milestone:, told_by:)
      @milestone = teammate_milestone
      @told_by = told_by
    end

    def call
      return Result.ok(@milestone) if @milestone.told_in_person?

      @milestone.update!(told_in_person_at: Time.current, told_in_person_by_teammate: @told_by)
      Result.ok(@milestone)
    rescue StandardError => e
      Result.err(e.message)
    end
  end
end
