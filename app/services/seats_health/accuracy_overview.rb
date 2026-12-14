# frozen_string_literal: true

module SeatsHealth
  # Org-level Seats Health: whether the seat map mirrors the living org.
  # Unhealthy signals:
  #   A — active employment tenures with no seat
  #   B — open seats with blank job_posting_url (not yet past needed-by)
  #   C — open seats past needed-by still missing job_posting_url (stale subset of B)
  #   D — unarchived titles with zero seats
  #   E — non-archived seats whose state does not match tenures
  class AccuracyOverview
    TenureWithoutSeat = Struct.new(:tenure, :teammate, :person, :position, keyword_init: true)
    OpenWithoutPosting = Struct.new(:seat, :stale, keyword_init: true)
    TitleWithoutSeat = Struct.new(:title, keyword_init: true)
    MismatchedSeat = Struct.new(:seat, :reason, keyword_init: true)

    Result = Struct.new(
      :tenures_without_seats,
      :open_without_posting,
      :stale_open_without_posting,
      :titles_without_seats,
      :mismatched_seats,
      :tenures_without_seats_count,
      :open_without_posting_count,
      :stale_open_without_posting_count,
      :titles_without_seats_count,
      :mismatched_seats_count,
      :issue_count,
      keyword_init: true
    )

    def initialize(organization:, reference_date: Date.current)
      @organization = organization
      @reference_date = reference_date
    end

    def call
      tenures = load_tenures_without_seats
      open_rows = load_open_without_posting
      stale_rows = open_rows.select(&:stale)
      fresh_open_rows = open_rows.reject(&:stale)
      titles = load_titles_without_seats
      mismatched = load_mismatched_seats

      Result.new(
        tenures_without_seats: tenures,
        open_without_posting: fresh_open_rows,
        stale_open_without_posting: stale_rows,
        titles_without_seats: titles,
        mismatched_seats: mismatched,
        tenures_without_seats_count: tenures.size,
        open_without_posting_count: fresh_open_rows.size,
        stale_open_without_posting_count: stale_rows.size,
        titles_without_seats_count: titles.size,
        mismatched_seats_count: mismatched.size,
        issue_count: tenures.size + open_rows.size + titles.size + mismatched.size
      )
    end

    private

    def load_tenures_without_seats
      EmploymentTenure.active
        .where(company: @organization, seat_id: nil)
        .includes(company_teammate: :person, position: :title)
        .order(started_at: :desc)
        .map do |tenure|
          teammate = tenure.company_teammate
          TenureWithoutSeat.new(
            tenure: tenure,
            teammate: teammate,
            person: teammate&.person,
            position: tenure.position
          )
        end
    end

    def load_open_without_posting
      Seat.for_organization(@organization)
        .open
        .where("job_posting_url IS NULL OR BTRIM(job_posting_url) = ''")
        .includes(:title, :employment_tenures)
        .order(:seat_needed_by, :id)
        .map do |seat|
          OpenWithoutPosting.new(
            seat: seat,
            stale: seat.seat_needed_by.present? && seat.seat_needed_by < @reference_date
          )
        end
    end

    def load_titles_without_seats
      titles = @organization.titles.unarchived.includes(:department).order(:external_title).to_a
      return [] if titles.empty?

      title_ids_with_seats = Seat.left_joins(:seat_titles)
        .where("seats.title_id IN (:ids) OR seat_titles.title_id IN (:ids)", ids: titles.map(&:id))
        .pluck(Arel.sql("DISTINCT COALESCE(seat_titles.title_id, seats.title_id)"))
        .to_set

      titles.reject { |title| title_ids_with_seats.include?(title.id) }
        .map { |title| TitleWithoutSeat.new(title: title) }
    end

    def load_mismatched_seats
      Seat.for_organization(@organization)
        .where.not(state: :archived)
        .includes(:employment_tenures, :title)
        .order(:seat_needed_by, :id)
        .filter_map do |seat|
          reason = mismatch_reason(seat)
          next if reason.blank?

          MismatchedSeat.new(seat: seat, reason: reason)
        end
    end

    # Mirrors Seat#needs_reconciliation? without reloading associations.
    def mismatch_reason(seat)
      active = seat.employment_tenures.any? { |tenure| tenure.ended_at.nil? }
      ever_filled = seat.employment_tenures.any?

      case seat.state
      when "filled"
        active ? nil : "Marked filled but has no active tenure"
      when "open"
        active ? "Open but has an active tenure (should be filled)" : nil
      when "closed"
        active ? "Closed but has an active tenure" : nil
      when "archived"
        if active
          "Archived but has an active tenure"
        elsif ever_filled
          "Archived after being filled — restore or leave closed"
        end
      when "draft", "being_considered"
        if active
          "#{seat.state.humanize} but has an active tenure"
        elsif ever_filled
          "#{seat.state.humanize} but has past tenures"
        end
      end
    end
  end
end
