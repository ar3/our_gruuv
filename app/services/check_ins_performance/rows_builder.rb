# frozen_string_literal: true

module CheckInsPerformance
  # Batch teammate rows for the Check-ins Performance pull (bonus / attainment inputs).
  # Ratings: latest official finalized only. Overdue: Required Clarity Needs Attention.
  # Overdue×rating % uses (overdue ∧ rating) / all required items of that type.
  class RowsBuilder
    RATING_KEYS = %w[exceeding meeting working_to_meet].freeze

    def initialize(organization:, teammates:)
      @organization = organization
      @teammates = Array(teammates)
      @company = organization.root_company || organization
    end

    def call
      return [] if @teammates.empty?

      preload!
      @teammates.map { |teammate| build_row(teammate) }
    end

    private

    attr_reader :organization, :company

    def preload!
      @teammate_ids = @teammates.map(&:id)
      @eh_by_teammate_id = CheckInsHealthEngagementHealthSupport.records_by_teammate_id(
        organization: organization,
        teammate_ids: @teammate_ids
      )
      @tenures_by_teammate_id = AssignmentTenure
        .joins(:assignment)
        .where(teammate_id: @teammate_ids, ended_at: nil)
        .where("assignment_tenures.anticipated_energy_percentage > 0")
        .where(assignments: { company_id: company.id })
        .includes(:assignment)
        .group_by(&:teammate_id)

      assignment_ids = []
      aspiration_ids = []
      @eh_by_teammate_id.each_value do |records|
        CheckInsHealthEngagementHealthSupport.items_for(records).each do |item|
          assignment_ids << item.entity_id if item.entity_type == "Assignment"
          aspiration_ids << item.entity_id if item.entity_type == "Aspiration"
        end
      end
      @tenures_by_teammate_id.each_value do |tenures|
        tenures.each { |tenure| assignment_ids << tenure.assignment_id }
      end
      assignment_ids.uniq!
      aspiration_ids.uniq!

      @assignment_check_ins = latest_by_teammate_and_fk(
        AssignmentCheckIn.where(teammate_id: @teammate_ids, assignment_id: assignment_ids),
        :assignment_id
      )
      @aspiration_check_ins = latest_by_teammate_and_fk(
        AspirationCheckIn.where(teammate_id: @teammate_ids, aspiration_id: aspiration_ids),
        :aspiration_id
      )
      @position_check_ins = latest_position_check_ins
      @required_assignment_ids_by_teammate_id = required_assignment_ids_by_teammate
    end

    def latest_by_teammate_and_fk(scope, fk)
      return {} if scope.none?

      scope.closed.order(official_check_in_completed_at: :desc).each_with_object({}) do |check_in, memo|
        key = [check_in.teammate_id, check_in.public_send(fk)]
        memo[key] ||= check_in
      end
    end

    def latest_position_check_ins
      PositionCheckIn
        .where(teammate_id: @teammate_ids)
        .closed
        .order(official_check_in_completed_at: :desc)
        .each_with_object({}) do |check_in, memo|
          memo[check_in.teammate_id] ||= check_in
        end
    end

    def required_assignment_ids_by_teammate
      EmploymentTenure
        .where(company: company, teammate_id: @teammate_ids, ended_at: nil)
        .includes(position: :position_assignments)
        .each_with_object(Hash.new { |h, k| h[k] = [] }) do |tenure, memo|
          next unless tenure.position

          memo[tenure.teammate_id] = tenure.position.required_assignments.map(&:assignment_id)
        end
    end

    def build_row(teammate)
      records = @eh_by_teammate_id[teammate.id] || []
      aspiration_items = CheckInsHealthEngagementHealthSupport.items_for(records, entity_type: "Aspiration")
      assignment_items = CheckInsHealthEngagementHealthSupport.items_for(records, entity_type: "Assignment")
      position_items = CheckInsHealthEngagementHealthSupport.items_for(records, entity_type: "Position")
      tenures = @tenures_by_teammate_id[teammate.id] || []
      energy_by_assignment_id = tenures.to_h { |t| [t.assignment_id, t.anticipated_energy_percentage.to_i] }
      total_energy = energy_by_assignment_id.values.sum

      values = rating_mix_for(
        items: aspiration_items,
        rating_for: ->(item) { @aspiration_check_ins[[teammate.id, item.entity_id]]&.official_rating }
      )
      assignment_count = rating_mix_for(
        items: assignment_items,
        rating_for: ->(item) { @assignment_check_ins[[teammate.id, item.entity_id]]&.official_rating }
      )
      assignment_energy = energy_mix_for(
        items: assignment_items,
        energy_by_id: energy_by_assignment_id,
        rating_for: ->(item) { @assignment_check_ins[[teammate.id, item.entity_id]]&.official_rating }
      )

      active_assignment_ids = energy_by_assignment_id.keys
      required_ids = @required_assignment_ids_by_teammate_id[teammate.id] || []
      missing_required_ids = required_ids - active_assignment_ids

      position_ci = @position_check_ins[teammate.id]
      position_item = position_items.first
      position_rating = position_ci&.official_rating

      {
        teammate: teammate,
        person: teammate.person,
        manager_teammate: Goals::HealthManagerPerson.manager_teammate_for(teammate, company: company),
        pending_health: records.blank?,
        values: values,
        assignment_energy_total: total_energy,
        assignment_energy: assignment_energy,
        assignment_count_total: assignment_items.size,
        assignment_count: assignment_count,
        missing_required_assignments_count: missing_required_ids.size,
        position: {
          rating_label: position_rating_label(position_rating),
          overdue: position_item&.status == EngagementHealth::NEEDS_ATTENTION,
          last_checked_in_on: position_ci&.official_check_in_completed_at&.to_date,
          never_checked_in: position_ci.nil? || position_rating.blank?
        }
      }
    end

    def rating_mix_for(items:, rating_for:)
      total = items.size
      counts = RATING_KEYS.index_with(0)
      overdue_counts = RATING_KEYS.index_with(0)
      never_checked_in = 0

      items.each do |item|
        rating = rating_for.call(item).to_s
        overdue = item.status == EngagementHealth::NEEDS_ATTENTION
        if RATING_KEYS.include?(rating)
          counts[rating] += 1
          overdue_counts[rating] += 1 if overdue
        else
          never_checked_in += 1
        end
      end

      {
        total: total,
        never_checked_in_count: never_checked_in,
        pct: percent_hash(counts, total),
        overdue_pct: percent_hash(overdue_counts, total)
      }
    end

    def energy_mix_for(items:, energy_by_id:, rating_for:)
      total_energy = items.sum { |item| energy_by_id[item.entity_id].to_i }
      energy = RATING_KEYS.index_with(0)
      overdue_energy = RATING_KEYS.index_with(0)
      never_checked_in_energy = 0

      items.each do |item|
        e = energy_by_id[item.entity_id].to_i
        next if e <= 0

        rating = rating_for.call(item).to_s
        overdue = item.status == EngagementHealth::NEEDS_ATTENTION
        if RATING_KEYS.include?(rating)
          energy[rating] += e
          overdue_energy[rating] += e if overdue
        else
          never_checked_in_energy += e
        end
      end

      {
        total_energy: total_energy,
        never_checked_in_energy: never_checked_in_energy,
        never_checked_in_energy_pct: pct(never_checked_in_energy, total_energy),
        pct: percent_hash(energy, total_energy),
        overdue_pct: percent_hash(overdue_energy, total_energy)
      }
    end

    def percent_hash(numerators, denominator)
      RATING_KEYS.index_with { |key| pct(numerators[key], denominator) }
    end

    def pct(numerator, denominator)
      return nil if denominator.nil? || denominator.to_f.zero?

      (numerator.to_f / denominator * 100).round(1)
    end

    def position_rating_label(rating)
      return nil if rating.blank?

      data = EmploymentTenure::POSITION_RATINGS[rating.to_i]
      data ? "#{data[:emoji]} #{data[:label]}" : rating.to_s
    end
  end
end
