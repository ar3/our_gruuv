# frozen_string_literal: true

module Assignments
  module BlobMigration
    # Split required_activities markdown into candidate lines for classification.
    class LineSplitter
      def self.call(text)
        new(text).call
      end

      def initialize(text)
        @text = text.to_s
      end

      def call
        @text
          .split(/\r?\n+/)
          .map { |line| clean_line(line) }
          .reject(&:blank?)
      end

      private

      def clean_line(line)
        line
          .to_s
          .gsub(/\A\s*[-*•]+\s*/, "")
          .gsub(/\A\#{1,6}\s*/, "")
          .gsub(/\A\d+[.)]\s+/, "")
          .gsub(/\s+/, " ")
          .strip
      end
    end
  end
end
