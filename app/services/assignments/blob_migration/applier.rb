# frozen_string_literal: true

module Assignments
  module BlobMigration
    # Apply a frozen report: create activity outcomes + live org-wide playbook docs.
    class Applier
      Result = Struct.new(:applied, :skipped, :errors, keyword_init: true)

      def self.call(**kwargs) = new(**kwargs).call

      def initialize(report:, organization: nil)
        @report = deep_stringify(report)
        @organization = organization || resolve_organization!
      end

      def call
        validate_report!
        owner = maap_owner!
        applied = []
        skipped = []
        errors = []

        Array(@report["assignments"]).each do |row|
          begin
            outcome = apply_row(row, owner: owner)
            if outcome[:status] == :skipped
              skipped << outcome
            else
              applied << outcome
            end
          rescue StandardError => e
            errors << {
              "assignment_id" => row["assignment_id"],
              "title" => row["title"],
              "error" => e.message
            }
          end
        end

        Result.new(applied: applied, skipped: skipped, errors: errors)
      end

      private

      def resolve_organization!
        org_id = @report.dig("organization", "id")
        org = Organization.find_by(id: org_id)
        raise ArgumentError, "organization id=#{org_id} not found" if org.nil?

        org
      end

      def validate_report!
        version = @report["version"].to_i
        raise ArgumentError, "unsupported report version #{@report["version"].inspect}" unless version == REPORT_VERSION

        report_org_id = @report.dig("organization", "id").to_i
        if report_org_id != @organization.id
          raise ArgumentError, "report organization #{report_org_id} does not match #{@organization.id}"
        end
      end

      def maap_owner!
        owner = CompanyTeammate.with_maap_management.where(organization: @organization).order(:id).first
        raise ArgumentError, "no MAAP admin teammate found for #{@organization.name}" if owner.nil?

        owner
      end

      def apply_row(row, owner:)
        assignment_id = row["assignment_id"]
        assignment = Assignment.unarchived.find_by(id: assignment_id, company: @organization)
        raise ArgumentError, "assignment #{assignment_id} not found" if assignment.nil?

        if BlobMigration.already_migrated?(@organization, assignment.id) || row["already_migrated"]
          return {
            status: :skipped,
            assignment_id: assignment.id,
            title: assignment.title,
            reason: "already_migrated"
          }
        end

        created_outcome_ids = []
        document_id = nil

        ActiveRecord::Base.transaction do
          Array(row["outcomes_to_create"]).each do |outcome_row|
            description = outcome_row["description"].to_s.strip
            next if description.blank?
            next if duplicate_outcome?(assignment, description)

            outcome = assignment.assignment_outcomes.create!(
              description: description,
              outcome_type: "activity_or_output"
            )
            created_outcome_ids << outcome.id
          end

          doc_payload = row["handbook_doc"] || {}
          if doc_payload["create"]
            document = create_handbook_document!(
              assignment: assignment,
              owner: owner,
              source_id: row["source_id"].presence || BlobMigration.source_id_for(assignment.id),
              payload: doc_payload
            )
            document_id = document.id
          elsif created_outcome_ids.any?
            # Activities-only migration still needs an idempotency marker doc.
            document = create_handbook_document!(
              assignment: assignment,
              owner: owner,
              source_id: row["source_id"].presence || BlobMigration.source_id_for(assignment.id),
              payload: {
                "title" => "#{assignment.title} — Handbook (migrated)",
                "kind" => "playbook",
                "sections" => [
                  {
                    "heading" => "Migration note",
                    "body" => "Required activities were migrated to activity outcomes. No handbook or leftover activity prose remained."
                  }
                ]
              }
            )
            document_id = document.id
          end
        end

        {
          status: :applied,
          assignment_id: assignment.id,
          title: assignment.title,
          outcome_ids: created_outcome_ids,
          document_id: document_id
        }
      end

      def duplicate_outcome?(assignment, description)
        key = normalize_key(description)
        assignment.assignment_outcomes.any? { |outcome| normalize_key(outcome.description) == key }
      end

      def create_handbook_document!(assignment:, owner:, source_id:, payload:)
        existing = BlobMigration.migrated_document_for(@organization, assignment.id)
        return existing if existing

        document = Document.new(
          organization: @organization,
          title: payload["title"].presence || "#{assignment.title} — Handbook (migrated)",
          kind: payload["kind"].presence || "playbook",
          owner: owner,
          owner_type: "CompanyTeammate",
          author_teammate: owner,
          source_system: SOURCE_SYSTEM,
          source_id: source_id,
          published_at: Time.current,
          verified_at: Time.current
        )
        document.assign_viewer_from_key!("Organization_#{@organization.id}")
        document.blocks_json = blocks_for_sections(Array(payload["sections"]))
        document.save!
        document.document_links.find_or_create_by!(linkable: assignment)
        document
      end

      def blocks_for_sections(sections)
        blocks = []
        sections.each do |section|
          heading = section["heading"].to_s.strip
          body = section["body"].to_s.strip
          next if heading.blank? && body.blank?

          if heading.present?
            blocks << {
              "id" => SecureRandom.uuid,
              "type" => "heading",
              "props" => { "level" => 2 },
              "content" => [{ "type" => "text", "text" => heading, "styles" => {} }]
            }
          end

          body.to_s.split(/\r?\n+/).each do |paragraph|
            text = paragraph.strip
            next if text.blank?

            blocks << {
              "id" => SecureRandom.uuid,
              "type" => "paragraph",
              "content" => [{ "type" => "text", "text" => text, "styles" => {} }]
            }
          end
        end

        blocks.presence || [
          {
            "id" => SecureRandom.uuid,
            "type" => "paragraph",
            "content" => [{ "type" => "text", "text" => "Migrated from assignment blobs.", "styles" => {} }]
          }
        ]
      end

      def normalize_key(text)
        text.to_s.downcase.gsub(/\s+/, " ").strip.sub(/\.\z/, "")
      end

      def deep_stringify(value)
        case value
        when Hash
          value.each_with_object({}) { |(k, v), memo| memo[k.to_s] = deep_stringify(v) }
        when Array
          value.map { |item| deep_stringify(item) }
        else
          value
        end
      end
    end
  end
end
