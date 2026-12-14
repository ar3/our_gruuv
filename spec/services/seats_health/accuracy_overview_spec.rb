# frozen_string_literal: true

require "rails_helper"

RSpec.describe SeatsHealth::AccuracyOverview do
  let(:organization) { create(:organization, :company) }
  let(:major_level) { create(:position_major_level) }
  let(:title) { create(:title, company: organization, position_major_level: major_level, external_title: "Engineer") }
  let(:reference_date) { Date.new(2026, 6, 15) }

  def overview
    described_class.new(organization: organization, reference_date: reference_date).call
  end

  it "flags active tenures without seats" do
    tenure = create(:employment_tenure, company: organization, seat: nil)
    result = overview

    expect(result.tenures_without_seats_count).to eq(1)
    expect(result.tenures_without_seats.first.tenure).to eq(tenure)
  end

  it "splits open seats missing posting URL into fresh vs stale" do
    fresh = create(:seat, :open, title: title, seat_needed_by: reference_date + 10.days, job_posting_url: nil)
    stale = create(
      :seat,
      :open,
      title: create(:title, company: organization, position_major_level: major_level, external_title: "Manager"),
      seat_needed_by: reference_date - 1.day,
      job_posting_url: "   "
    )
    create(
      :seat,
      :open,
      title: create(:title, company: organization, position_major_level: major_level, external_title: "Director"),
      seat_needed_by: reference_date - 5.days,
      job_posting_url: "https://jobs.example.com/director"
    )
    create(:seat, :being_considered, title: title, seat_needed_by: reference_date - 30.days)

    result = overview

    expect(result.open_without_posting.map(&:seat)).to eq([fresh])
    expect(result.stale_open_without_posting.map(&:seat)).to eq([stale])
    expect(result.issue_count).to be >= 2
  end

  it "flags unarchived titles with no seats" do
    lonely = create(:title, company: organization, position_major_level: major_level, external_title: "Lonely Title")
    create(:seat, :draft, title: title, seat_needed_by: reference_date)

    result = overview

    expect(result.titles_without_seats.map { |row| row.title.id }).to include(lonely.id)
    expect(result.titles_without_seats.map { |row| row.title.id }).not_to include(title.id)
  end

  it "flags state/tenure mismatches without reloading" do
    seat = create(:seat, :open, title: title, seat_needed_by: reference_date + 1.month)
    # Bypass tenure callbacks so state is filled with no tenures attached.
    seat.update_columns(state: "filled")

    result = overview

    expect(result.mismatched_seats_count).to eq(1)
    expect(result.mismatched_seats.first.seat).to eq(seat)
    expect(result.mismatched_seats.first.reason).to include("no active tenure")
  end
end
