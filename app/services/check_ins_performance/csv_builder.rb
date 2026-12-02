# frozen_string_literal: true

require "csv"

module CheckInsPerformance
  class CsvBuilder
    def initialize(organization:, teammates:)
      @organization = organization
      @teammates = Array(teammates)
    end

    def call
      rows = RowsBuilder.new(organization: @organization, teammates: @teammates).call
      CSV.generate(headers: true) do |csv|
        csv << headers
        rows.each { |row| csv << csv_row(row) }
      end
    end

    private

    def headers
      [
        "Name",
        "Email",
        "Manager Name",
        "Values % Exceeding",
        "Values % Meeting",
        "Values % Working to Meet",
        "OVERDUE Values % Exceeding",
        "OVERDUE Values % Meeting",
        "OVERDUE Values % Working to Meet",
        "Values Never Checked-in Count",
        "Assignment Energy Total",
        "Assignment Energy % Exceeding",
        "Assignment Energy % Meeting",
        "Assignment Energy % Working to Meet",
        "OVERDUE Assignment Energy % Exceeding",
        "OVERDUE Assignment Energy % Meeting",
        "OVERDUE Assignment Energy % Working to Meet",
        "Assignment Energy Never Checked-in %",
        "Assignment Count Total",
        "Assignment Count % Exceeding",
        "Assignment Count % Meeting",
        "Assignment Count % Working to Meet",
        "OVERDUE Assignment Count % Exceeding",
        "OVERDUE Assignment Count % Meeting",
        "OVERDUE Assignment Count % Working to Meet",
        "Assignment Never Checked-in Count",
        "Missing Required Assignments Count",
        "Position Rating",
        "Position Overdue",
        "Position Last Checked-in Date",
        "Position Never Checked-in"
      ]
    end

    def csv_row(row)
      values = row[:values]
      energy = row[:assignment_energy]
      count = row[:assignment_count]
      position = row[:position]

      [
        row[:person]&.display_name.to_s,
        row[:person]&.email.to_s,
        row[:manager_teammate]&.person&.display_name.to_s,
        format_pct(values[:pct]["exceeding"]),
        format_pct(values[:pct]["meeting"]),
        format_pct(values[:pct]["working_to_meet"]),
        format_pct(values[:overdue_pct]["exceeding"]),
        format_pct(values[:overdue_pct]["meeting"]),
        format_pct(values[:overdue_pct]["working_to_meet"]),
        values[:never_checked_in_count],
        row[:assignment_energy_total],
        format_pct(energy[:pct]["exceeding"]),
        format_pct(energy[:pct]["meeting"]),
        format_pct(energy[:pct]["working_to_meet"]),
        format_pct(energy[:overdue_pct]["exceeding"]),
        format_pct(energy[:overdue_pct]["meeting"]),
        format_pct(energy[:overdue_pct]["working_to_meet"]),
        format_pct(energy[:never_checked_in_energy_pct]),
        row[:assignment_count_total],
        format_pct(count[:pct]["exceeding"]),
        format_pct(count[:pct]["meeting"]),
        format_pct(count[:pct]["working_to_meet"]),
        format_pct(count[:overdue_pct]["exceeding"]),
        format_pct(count[:overdue_pct]["meeting"]),
        format_pct(count[:overdue_pct]["working_to_meet"]),
        count[:never_checked_in_count],
        row[:missing_required_assignments_count],
        position[:rating_label].to_s,
        position[:overdue] ? "Yes" : "No",
        position[:last_checked_in_on]&.iso8601.to_s,
        position[:never_checked_in] ? "Yes" : "No"
      ]
    end

    def format_pct(value)
      return "" if value.nil?

      "#{value}%"
    end
  end
end
