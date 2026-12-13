# frozen_string_literal: true

require "json"

module Assignments
  module BlobMigration
    class ReportStore
      def self.write(report, path: nil)
        path = Pathname(path.presence || default_path(report))
        path.dirname.mkpath
        path.write(JSON.pretty_generate(report))
        path
      end

      def self.read(path)
        JSON.parse(Pathname(path).read)
      end

      def self.default_path(report)
        org_name = report.dig("organization", "name").to_s.parameterize.presence || "organization"
        stamp = Time.current.strftime("%Y%m%d-%H%M%S")
        DEFAULT_REPORT_DIR.join("#{org_name}-blob-migration-#{stamp}.json")
      end
    end
  end
end
