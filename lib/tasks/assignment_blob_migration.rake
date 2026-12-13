# frozen_string_literal: true

namespace :assignments do
  namespace :blob_migration do
    desc "Dry-run: write a frozen CareerPlug (or ORG_NAME) blob migration report to tmp/"
    task report: :environment do
      org_name = ENV.fetch("ORG_NAME", Assignments::BlobMigration::DEFAULT_ORG_NAME)
      organization = Organization.find_by(name: org_name)
      abort "Organization #{org_name.inspect} not found" if organization.nil?

      classify = ENV["HEURISTIC_ONLY"].to_s != "1"
      report = Assignments::BlobMigration::ReportBuilder.call(
        organization: organization,
        classify: classify
      )
      path = Assignments::BlobMigration::ReportStore.write(report, path: ENV["REPORT_PATH"].presence)

      actionable = report["assignments"].reject { |row| row["already_migrated"] }
      outcome_count = actionable.sum { |row| Array(row["outcomes_to_create"]).size }
      doc_count = actionable.count { |row| row.dig("handbook_doc", "create") }

      puts "Wrote #{path}"
      puts "Assignments considered: #{report["assignments"].size}"
      puts "Already migrated (skipped): #{report["assignments"].count { |row| row["already_migrated"] }}"
      puts "Actionable: #{actionable.size}"
      puts "Outcomes to create: #{outcome_count}"
      puts "Handbook docs to create: #{doc_count}"
      puts "Classifier: #{report["classifier"]} (prompt #{report["prompt_version"]})"
    end

    desc "Apply a frozen blob migration report (REPORT_PATH=...)"
    task apply: :environment do
      path = ENV["REPORT_PATH"].presence
      abort "Set REPORT_PATH to the frozen report JSON" if path.blank?
      abort "Report not found: #{path}" unless File.exist?(path)

      report = Assignments::BlobMigration::ReportStore.read(path)
      org_id = report.dig("organization", "id")
      organization = Organization.find_by(id: org_id)
      abort "Organization id=#{org_id} not found" if organization.nil?

      result = Assignments::BlobMigration::Applier.call(report: report, organization: organization)

      puts "Applied: #{result.applied.size}"
      puts "Skipped: #{result.skipped.size}"
      puts "Errors: #{result.errors.size}"
      result.errors.each do |error|
        puts "  - assignment #{error["assignment_id"]} (#{error["title"]}): #{error["error"]}"
      end
      abort "Apply finished with errors" if result.errors.any?
    end
  end
end
