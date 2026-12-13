# frozen_string_literal: true

module Assignments
  module BlobMigration
    # Build a frozen JSON report of proposed outcome + handbook-doc writes.
    class ReportBuilder
      def self.call(**kwargs) = new(**kwargs).call

      def initialize(organization:, classify: true)
        @organization = organization
        @classify = classify
      end

      def call
        assignments = scoped_assignments
        rows = assignments.map { |assignment| build_row(assignment) }

        {
          "version" => REPORT_VERSION,
          "generated_at" => Time.current.iso8601,
          "organization" => {
            "id" => @organization.id,
            "name" => @organization.name
          },
          "prompt_version" => Llm::AssignmentBlobLineClassifier.prompt_version,
          "classifier" => @classify ? "llm_with_heuristic_fallback" : "heuristic_only",
          "assignments" => rows
        }
      end

      private

      def scoped_assignments
        Assignment
          .unarchived
          .where(company: @organization)
          .includes(:assignment_outcomes)
          .ordered
          .select { |assignment| needs_consideration?(assignment) }
      end

      def needs_consideration?(assignment)
        assignment.required_activities.to_s.strip.present? || assignment.handbook.to_s.strip.present?
      end

      def build_row(assignment)
        source_id = BlobMigration.source_id_for(assignment.id)
        already = BlobMigration.already_migrated?(@organization, assignment.id)

        lines = LineSplitter.call(assignment.required_activities)
        dispositions = classify_lines(lines)
        existing_descriptions = assignment.assignment_outcomes.map { |o| normalize_key(o.description) }

        outcomes = []
        leftovers = []
        lines.each do |line|
          disposition = dispositions[line] || "leftover"
          cleaned = light_cleanup(line)
          next if cleaned.blank?

          if disposition == "activity_or_output"
            if existing_descriptions.include?(normalize_key(cleaned))
              leftovers << line
            else
              outcomes << {
                "description" => cleaned,
                "outcome_type" => "activity_or_output",
                "source_line" => line
              }
              existing_descriptions << normalize_key(cleaned)
            end
          else
            leftovers << line
          end
        end

        handbook_body = assignment.handbook.to_s.strip
        create_doc = handbook_body.present? || leftovers.any?

        {
          "assignment_id" => assignment.id,
          "title" => assignment.title,
          "source_id" => source_id,
          "already_migrated" => already,
          "skip_reason" => already ? "already_migrated" : nil,
          "required_activities_present" => assignment.required_activities.to_s.strip.present?,
          "handbook_present" => handbook_body.present?,
          "outcomes_to_create" => already ? [] : outcomes,
          "handbook_doc" => handbook_doc_payload(
            assignment: assignment,
            create: !already && create_doc,
            handbook_body: handbook_body,
            leftovers: leftovers
          )
        }
      end

      def classify_lines(lines)
        return {} if lines.empty?

        if @classify
          Llm::AssignmentBlobLineClassifier.dispositions_for(
            lines,
            organization_id: @organization.id
          )
        else
          lines.index_with { |line| Llm::AssignmentBlobLineClassifier.heuristic_disposition(line) }
        end
      end

      def handbook_doc_payload(assignment:, create:, handbook_body:, leftovers:)
        sections = []
        if handbook_body.present?
          sections << { "heading" => "Handbook", "body" => handbook_body }
        end
        if leftovers.any?
          sections << {
            "heading" => "From required activities",
            "body" => leftovers.map { |line| "- #{line}" }.join("\n")
          }
        end

        {
          "create" => create,
          "title" => "#{assignment.title} — Handbook (migrated)",
          "kind" => "playbook",
          "sections" => sections
        }
      end

      def light_cleanup(line)
        line.to_s.gsub(/\s+/, " ").strip.sub(/\.\z/, "")
      end

      def normalize_key(text)
        text.to_s.downcase.gsub(/\s+/, " ").strip.sub(/\.\z/, "")
      end
    end
  end
end
