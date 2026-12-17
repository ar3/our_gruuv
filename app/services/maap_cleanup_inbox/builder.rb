# frozen_string_literal: true

module MaapCleanupInbox
  # Org-wide MAAP cleanup inbox: mismatches and gaps that keep a MAAP from being "clean".
  # Counts always; item rows only for expanded subtypes.
  class Builder
    Action = Data.define(:label, :url, :disabled, :disabled_reason) do
      def initialize(label:, url:, disabled: false, disabled_reason: nil)
        super
      end
    end
    Item = Data.define(
      :id,
      :subtype_key,
      :teammate_id,
      :person_name,
      :title,
      :subtitle,
      :actions,
      :lines,
      :known_for_now_write
    ) do
      def initialize(id:, subtype_key:, teammate_id:, person_name:, title:, subtitle:, actions:, lines: [], known_for_now_write: nil)
        super
      end
    end
    KnownForNowWrite = Data.define(:teammate_id, :default_revisit_on, :submit_label, :allowed, :disabled_reason)
    Badge = Data.define(:label, :count)
    SubtypeSummary = Data.define(:key, :label, :count, :items, :expanded, :badges) do
      def initialize(key:, label:, count:, items:, expanded:, badges: [])
        super
      end
    end
    Section = Data.define(:key, :label, :subtypes)

    SECTION_DEFS = [
      { key: :submitted_maap_proposals, label: "Submitted MAAP proposals" },
      { key: :seat_position_alignment, label: "Seat ↔ Position Alignment" },
      { key: :required_assignment_alignment, label: "Required Assignments" }
    ].freeze

    def self.call(organization:, viewing_teammate: nil, expanded_subtype_keys: [], routes: Rails.application.routes.url_helpers)
      new(
        organization: organization,
        viewing_teammate: viewing_teammate,
        expanded_subtype_keys: expanded_subtype_keys,
        routes: routes
      ).call
    end

    def initialize(organization:, viewing_teammate:, expanded_subtype_keys:, routes:)
      @organization = organization
      @viewing_teammate = viewing_teammate
      @expanded = Array(expanded_subtype_keys).map(&:to_s).to_set
      @routes = routes
    end

    def call
      SECTION_DEFS.map { |defn| build_section(defn) }
    end

    private

    attr_reader :organization, :expanded, :routes

    def build_section(defn)
      Section.new(
        key: defn[:key],
        label: defn[:label],
        subtypes: send(:"#{defn[:key]}_subtypes")
      )
    end

    def subtype_summary(key, label, items:, count: nil, badges: [])
      key = key.to_sym
      is_expanded = expanded.include?(key.to_s)
      SubtypeSummary.new(
        key: key,
        label: label,
        count: count.nil? ? items.size : count,
        items: is_expanded ? items : [],
        expanded: is_expanded,
        badges: badges
      )
    end

    def submitted_maap_proposals_subtypes
      proposals = submitted_proposals
      items = if expanded.include?("submitted_maap_proposals")
        proposals.map { |proposal| submitted_proposal_item(proposal) }
      else
        []
      end

      [
        subtype_summary(
          :submitted_maap_proposals,
          "MAAP proposals awaiting apply or reject",
          items: items,
          count: proposals.size
        )
      ]
    end

    def submitted_proposals
      @submitted_proposals ||= MaapProposal
        .submitted
        .for_organization(organization)
        .includes(:proposer, :proposable, proposer: :person)
        .created_first
        .to_a
    end

    def submitted_proposal_item(proposal)
      proposer = proposal.proposer
      title = proposal.proposed_title.presence || "Untitled proposal"
      kind_label = proposal.create_kind? ? "Create" : "Edit"
      target = if proposal.ability_create?
        "new Ability"
      elsif proposal.seat_create?
        "new Seat"
      elsif proposal.title_create?
        "new Title"
      elsif proposal.team_create?
        "new Team"
      elsif proposal.position_create?
        "new Position"
      elsif proposal.create_kind?
        "new Assignment"
      elsif proposal.proposable_type == "Seat" && proposal.proposable
        proposal.proposable.display_name
      elsif proposal.proposable_type == "Assignment" && proposal.proposable
        proposal.proposable.title
      elsif proposal.proposable_type == "Ability" && proposal.proposable
        proposal.proposable.name
      elsif proposal.proposable_type == "Title" && proposal.proposable
        proposal.proposable.external_title
      elsif proposal.proposable_type == "Position" && proposal.proposable
        proposal.proposable.display_name
      elsif proposal.proposable.respond_to?(:name)
        proposal.proposable.name
      else
        proposal.proposable_type.to_s
      end

      review_url = if proposal.ability_create?
        routes.organization_maap_ability_create_path(organization, proposal)
      elsif proposal.seat_create?
        routes.organization_maap_seat_create_path(organization, proposal)
      elsif proposal.title_create?
        routes.organization_maap_title_create_path(organization, proposal)
      elsif proposal.team_create?
        routes.organization_maap_team_create_path(organization, proposal)
      elsif proposal.position_create?
        routes.organization_maap_position_create_path(organization, proposal)
      elsif proposal.create_kind?
        routes.organization_maap_assignment_create_path(organization, proposal)
      elsif proposal.proposable_type == "Assignment" && proposal.proposable
        routes.organization_assignment_maap_proposal_path(organization, proposal.proposable, proposal)
      elsif proposal.proposable_type == "Ability" && proposal.proposable
        routes.organization_ability_maap_proposal_path(organization, proposal.proposable, proposal)
      elsif proposal.proposable_type == "Seat" && proposal.proposable
        routes.organization_seat_maap_proposal_path(organization, proposal.proposable, proposal)
      elsif proposal.proposable_type == "Title" && proposal.proposable
        routes.organization_title_maap_proposal_path(organization, proposal.proposable, proposal)
      elsif proposal.proposable_type == "Position" && proposal.proposable
        routes.organization_position_maap_proposal_path(organization, proposal.proposable, proposal)
      end

      Item.new(
        id: "submitted-maap-proposal-#{proposal.id}",
        subtype_key: :submitted_maap_proposals,
        teammate_id: proposer&.id,
        person_name: person_name_for(proposer),
        title: "#{kind_label}: #{title}",
        subtitle: "Submitted proposal for #{target}",
        actions: [
          gated_action(
            label: "Review proposal",
            url: review_url,
            allowed: proposal_review_allowed?(proposal),
            disabled_reason: "You cannot open this proposal."
          )
        ].select { |action| action.url.present? }
      )
    end

    def seat_position_alignment_subtypes
      mismatched = mismatched_seat_position_tenures
      items = if expanded.include?("mismatched_seat_position")
        mismatched.map { |tenure| mismatched_seat_position_item(tenure) }
      else
        []
      end

      [
        subtype_summary(
          :mismatched_seat_position,
          "Active tenures where seat titles do not include the position title",
          items: items,
          count: mismatched.size
        )
      ]
    end

    def required_assignment_alignment_subtypes
      rows = required_assignment_gap_rows
      uncovered_count = rows.count { |row| row[:uncovered].any? }
      known_count = rows.count { |row| row[:known_for_now].any? }
      items = if expanded.include?("missing_required_assignments")
        rows.map { |row| required_assignment_gap_item(row) }
      else
        []
      end

      [
        subtype_summary(
          :missing_required_assignments,
          "Teammates whose current Position requires Assignments they do not hold",
          items: items,
          count: rows.size,
          badges: [
            Badge.new(label: "Uncovered", count: uncovered_count),
            Badge.new(label: "Known for now", count: known_count)
          ]
        )
      ]
    end

    def required_assignment_gap_rows
      @required_assignment_gap_rows ||= begin
        tenures = EmploymentTenure.active
          .where(company: organization)
          .includes(:position, company_teammate: :person, position: { position_assignments: :assignment })
          .to_a
        teammate_ids = tenures.map(&:teammate_id)
        held_ids_by_teammate = AssignmentTenure.active
          .where(teammate_id: teammate_ids)
          .pluck(:teammate_id, :assignment_id)
          .each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(teammate_id, assignment_id), memo|
            memo[teammate_id] << assignment_id
          end
        known_by_teammate = RequiredAssignmentKnownForNow.active
          .where(teammate_id: teammate_ids)
          .includes(:assignment)
          .group_by(&:teammate_id)

        tenures.filter_map do |tenure|
          teammate = tenure.company_teammate
          next unless day_to_day_allowed?(teammate)

          position = tenure.position
          next if position.blank?

          required_assignments = position.position_assignments.select(&:required?).map(&:assignment).compact
          next if required_assignments.empty?

          held_ids = held_ids_by_teammate[teammate.id]
          missing = required_assignments.reject { |assignment| held_ids.include?(assignment.id) }
          next if missing.empty?

          known_records = Array(known_by_teammate[teammate.id]).select { |record| record.position_id == position.id }
          known_by_assignment_id = known_records.index_by(&:assignment_id)
          uncovered = missing.reject { |assignment| known_by_assignment_id.key?(assignment.id) }
          known_for_now = missing.filter_map do |assignment|
            record = known_by_assignment_id[assignment.id]
            next unless record

            { assignment: assignment, revisit_on: record.revisit_on }
          end
          next if uncovered.empty? && known_for_now.empty?

          {
            tenure: tenure,
            teammate: teammate,
            position: position,
            uncovered: uncovered,
            known_for_now: known_for_now
          }
        end.sort_by { |row| person_name_for(row[:teammate]).downcase }
      end
    end

    def required_assignment_gap_item(row)
      teammate = row[:teammate]
      position = row[:position]
      uncovered = row[:uncovered]
      known_for_now = row[:known_for_now]
      casual = casual_name_for(teammate)
      lines = uncovered.map { |assignment| assignment.title }
      lines.concat(
        known_for_now.map do |entry|
          "#{entry[:assignment].title} — known for now until #{entry[:revisit_on].strftime('%B %d, %Y')}"
        end
      )
      default_date = known_for_now.map { |entry| entry[:revisit_on] }.min || RequiredAssignmentKnownForNow.default_revisit_on

      Item.new(
        id: "missing-required-assignments-#{teammate.id}",
        subtype_key: :missing_required_assignments,
        teammate_id: teammate.id,
        person_name: person_name_for(teammate),
        title: position.display_name,
        subtitle: missing_required_subtitle(uncovered.size, known_for_now.size),
        lines: lines,
        actions: [
          gated_action(
            label: "Set #{casual}'s Day-to-Day Assignments",
            url: routes.assignment_tenure_check_in_bypass_organization_company_teammate_path(organization, teammate),
            allowed: day_to_day_allowed?(teammate),
            disabled_reason: "You cannot set Day-to-Day Assignments for this person."
          ),
          gated_action(
            label: "Keep required Assignments aligned",
            url: routes.required_assignment_gap_curiosity_organization_company_teammate_path(organization, teammate),
            allowed: uncovered.any? && day_to_day_allowed?(teammate),
            disabled_reason: uncovered.empty? ? "Known-for-now gaps stay quiet until the revisit date." : "You cannot open this required Assignment check."
          ),
          gated_action(
            label: "Edit #{position.display_name} Assignments",
            url: routes.manage_assignments_organization_position_path(
              organization,
              position,
              return_to: routes.organization_maap_cleanup_inbox_path(organization, expand: ["missing_required_assignments"])
            ),
            allowed: position_assignments_allowed?(position),
            disabled_reason: "You need MAAP manage permission to edit Position Assignments."
          )
        ],
        known_for_now_write: KnownForNowWrite.new(
          teammate_id: teammate.id,
          default_revisit_on: default_date,
          submit_label: uncovered.any? ? "Known for now" : "Update revisit date",
          allowed: day_to_day_allowed?(teammate),
          disabled_reason: "You cannot mark known-for-now for this person."
        )
      )
    end

    def missing_required_subtitle(uncovered_count, known_count)
      parts = []
      parts << "#{uncovered_count} uncovered required #{'Assignment'.pluralize(uncovered_count)}" if uncovered_count.positive?
      parts << "#{known_count} known for now" if known_count.positive?
      parts.join(" · ")
    end

    def mismatched_seat_position_tenures
      @mismatched_seat_position_tenures ||= begin
        EmploymentTenure.active
          .where(company: organization)
          .where.not(seat_id: nil)
          .includes(:position, :seat, seat: :seat_titles, position: :title, company_teammate: :person)
          .select { |tenure| !tenure.seat.includes_title_id?(tenure.position.title_id) }
          .sort_by { |tenure| person_name_for(tenure.company_teammate).downcase }
      end
    end

    def mismatched_seat_position_item(tenure)
      teammate = tenure.company_teammate
      seat = tenure.seat
      position = tenure.position
      casual = casual_name_for(teammate)

      Item.new(
        id: "mismatched-seat-position-#{tenure.id}",
        subtype_key: :mismatched_seat_position,
        teammate_id: teammate.id,
        person_name: person_name_for(teammate),
        title: "#{seat.display_name} ↔ #{position.title.display_name}",
        subtitle: "Seat titles do not include this position's title",
        actions: [
          gated_action(
            label: "Change #{casual}'s Seat",
            url: routes.edit_organization_company_teammate_employment_tenure_path(
              organization,
              teammate,
              tenure
            ),
            allowed: tenure_edit_allowed?(tenure),
            disabled_reason: "You cannot change this person's seat."
          ),
          gated_action(
            label: "Add Positions to #{seat.display_name}",
            url: routes.manage_titles_organization_seat_path(organization, seat),
            allowed: seat_titles_allowed?(seat),
            disabled_reason: "You need MAAP manage permission to edit seat titles."
          )
        ]
      )
    end

    def gated_action(label:, url:, allowed:, disabled_reason:)
      Action.new(
        label: label,
        url: url,
        disabled: !allowed,
        disabled_reason: allowed ? nil : disabled_reason
      )
    end

    def pundit_user
      OpenStruct.new(user: @viewing_teammate, impersonating_teammate: nil)
    end

    def proposal_review_allowed?(proposal)
      return true if @viewing_teammate.blank?

      MaapProposalPolicy.new(pundit_user, proposal).show?
    end

    def tenure_edit_allowed?(tenure)
      return true if @viewing_teammate.blank?

      EmploymentTenurePolicy.new(pundit_user, tenure).update?
    end

    def seat_titles_allowed?(seat)
      return true if @viewing_teammate.blank?

      SeatPolicy.new(pundit_user, seat).update?
    end

    def day_to_day_allowed?(teammate)
      return true if @viewing_teammate.blank?
      return false if teammate.blank?

      has_manage_employment = OrganizationPolicy.new(pundit_user, organization).manage_employment?
      if @viewing_teammate == teammate
        has_manage_employment
      else
        @viewing_teammate.in_managerial_hierarchy_of?(teammate) || has_manage_employment
      end
    end

    def position_assignments_allowed?(position)
      return true if @viewing_teammate.blank?
      return false if position.blank?

      PositionPolicy.new(pundit_user, position).manage_assignments?
    end

    def person_name_for(teammate)
      teammate.person&.display_name || teammate.to_s
    end

    def casual_name_for(teammate)
      teammate.person&.casual_name.presence || person_name_for(teammate)
    end
  end
end
