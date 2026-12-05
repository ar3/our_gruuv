# frozen_string_literal: true

module LinkedWork
  class RecordWorkSystemInterest
    KNOWN_SYSTEMS = [
      ["asana", "Asana"],
      ["slack", "Slack"],
      ["jira", "Jira"],
      ["monday", "Monday"],
      ["linear", "Linear"],
      ["github", "GitHub"],
      ["trello", "Trello"]
    ].freeze

    Result = Struct.new(:success, :interest_submission, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(person:, systems:, other_text:)
      @person = person
      @systems = Array(systems).map(&:to_s).reject(&:blank?)
      @other_text = other_text.to_s.strip
    end

    def call
      labels = selected_labels
      return failure("Choose at least one system, or tell us what you use.") if labels.empty?

      submission = InterestSubmission.create(
        person: @person,
        source_page: "goal_linked_work",
        thing_interested_in: "Linked Work integration",
        why_interested: "We want to attach task-based work to goals.",
        current_solution: labels.join(", ")
      )
      return failure(submission.errors.full_messages.to_sentence) unless submission.persisted?

      Result.new(success: true, interest_submission: submission)
    end

    private

    def selected_labels
      known = KNOWN_SYSTEMS.filter_map do |key, label|
        label if @systems.include?(key)
      end
      known << @other_text if @systems.include?("other") && @other_text.present?
      known << @other_text if @other_text.present? && known.exclude?(@other_text)
      known.uniq
    end

    def failure(message)
      Result.new(success: false, error: message)
    end
  end
end
