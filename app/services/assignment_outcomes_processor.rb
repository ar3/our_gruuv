class AssignmentOutcomesProcessor
  attr_reader :assignment, :outcomes_text, :created_count, :skipped_count

  def initialize(assignment, outcomes_text)
    @assignment = assignment
    @outcomes_text = outcomes_text.to_s
    @created_count = 0
    @skipped_count = 0
  end

  def process
    return if @outcomes_text.blank?

    # Split by newlines, strip whitespace, and filter out empty lines
    descriptions = @outcomes_text.split("\n").map(&:strip).reject(&:blank?)
    new_descriptions = descriptions.reject do |description|
      AssignmentOutcome.find_by(assignment: @assignment, description: description)
    end
    classified_types = classify_new_descriptions(new_descriptions)

    descriptions.each do |description|
      process_outcome(description, classified_types)
    end

    if @created_count.positive?
      @assignment.reload.record_version_for_outcome_changes!(
        change_context: "Outcomes added from text (#{@created_count} new)"
      )
    end
  end

  private

  def classify_new_descriptions(descriptions)
    return {} if descriptions.empty?

    Llm::AssignmentOutcomeTypeClassifier.call(
      descriptions: descriptions,
      organization_id: @assignment.company_id,
      parent: @assignment
    )
  end

  def process_outcome(description, classified_types)
    # Check if outcome with exact same description already exists
    existing = AssignmentOutcome.find_by(
      assignment: @assignment,
      description: description
    )

    if existing
      # Skip existing outcomes - they may have attributes defined
      @skipped_count += 1
      return
    end

    outcome_type = classified_types[description].presence ||
      Llm::AssignmentOutcomeTypeClassifier.heuristic_type(description)

    AssignmentOutcome.create!(
      assignment: @assignment,
      description: description,
      outcome_type: outcome_type
    )

    @created_count += 1
  end
end
