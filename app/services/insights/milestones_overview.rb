# frozen_string_literal: true

module Insights
  # Aggregates timeframe-aware milestone program momentum, notification reach,
  # and certificate adoption/views/sharing for Insights: Milestones.
  class MilestonesOverview
    AWARD_KEY_SQL = "COALESCE(-teammate_milestones.milestone_award_id, teammate_milestones.id)"
    HALL_OF_FAME_LEVELS = [4, 5].freeze
    TOP_PEOPLE_LIMIT = 5
    MOTION_ABILITY_LIMIT = 6

    INTERNAL_CERT_URL_REGEX = %r{/teammate_milestones/(\d+)/certificate(?:[/?#]|$)}
    PUBLIC_CERT_URL_REGEX = %r{/people/\d+/milestones/(\d+)(?:[/?#]|$)}

    AwarderRow = Struct.new(:person, :count, :top_ability, :top_ability_count, keyword_init: true)
    AbilityMotionRow = Struct.new(:ability, :goal_teammates_count, :awarded_count, keyword_init: true) do
      def activity
        goal_teammates_count + awarded_count
      end
    end
    StyleRow = Struct.new(:key, :label, :icon, :tone, :count, :percentage, keyword_init: true)

    def initialize(organization:, range:)
      @organization = organization
      @range = range
    end

    def call
      {
        summary: build_summary,
        momentum: build_momentum,
        notifications: build_notifications,
        certificates: build_certificates
      }
    end

    private

    def base_scope
      @base_scope ||= begin
        scope = TeammateMilestone
          .joins(:company_teammate)
          .left_outer_joins(:milestone_award)
          .where(teammates: { organization_id: @organization.id })
        @range ? scope.where(attained_at: @range) : scope
      end
    end

    def build_summary
      total_milestones = base_scope.count
      total_awards = base_scope.distinct.count(Arel.sql(AWARD_KEY_SQL))
      unique_earners = base_scope.distinct.count(:teammate_id)
      hall_of_fame_count = base_scope.where(milestone_level: HALL_OF_FAME_LEVELS).distinct.count(Arel.sql(AWARD_KEY_SQL))
      cosigned_awards = base_scope
        .where.not(milestone_awards: { cosigner_signed_at: nil })
        .distinct
        .count(Arel.sql(AWARD_KEY_SQL))

      {
        total_milestones: total_milestones,
        total_awards: total_awards,
        unique_earners: unique_earners,
        hall_of_fame_count: hall_of_fame_count,
        cosigned_awards: cosigned_awards,
        cosign_rate: percentage(cosigned_awards, total_awards)
      }
    end

    def build_momentum
      {
        top_awarders: top_people(base_scope, "teammate_milestones.certifying_teammate_id"),
        top_cosigners: top_people(
          base_scope
            .where.not(milestone_awards: { cosigning_teammate_id: nil })
            .where.not(milestone_awards: { cosigner_signed_at: nil }),
          "milestone_awards.cosigning_teammate_id"
        ),
        abilities_in_motion: abilities_in_motion
      }
    end

    def build_notifications
      milestone_rows = base_scope.pluck(:id, :told_in_person_at)
      total = milestone_rows.size
      return empty_notifications if total.zero?

      milestone_ids = milestone_rows.map(&:first)
      told_in_person_ids = milestone_rows.filter_map { |id, told_at| id if told_at.present? }.to_set

      notification_pairs = Notification
        .where(
          notifiable_type: "TeammateMilestone",
          notifiable_id: milestone_ids,
          notification_type: [TeammateMilestone::RECIPIENT_DM_NOTIFICATION, TeammateMilestone::HALL_POST_NOTIFICATION],
          status: "sent_successfully"
        )
        .pluck(:notifiable_id, :notification_type)

      dm_ids = Set.new
      hall_ids = Set.new
      notification_pairs.each do |mid, ntype|
        dm_ids << mid if ntype == TeammateMilestone::RECIPIENT_DM_NOTIFICATION
        hall_ids << mid if ntype == TeammateMilestone::HALL_POST_NOTIFICATION
      end

      observation_ids = ObservableMoment
        .joins(:observations)
        .where(momentable_type: "TeammateMilestone", momentable_id: milestone_ids)
        .merge(Observation.published.not_journal.not_soft_deleted)
        .distinct
        .pluck(:momentable_id)
        .to_set

      any_notified_ids = dm_ids | hall_ids | told_in_person_ids | observation_ids
      unnotified_count = total - any_notified_ids.size

      {
        total: total,
        notified_count: any_notified_ids.size,
        notified_rate: percentage(any_notified_ids.size, total),
        unnotified_count: unnotified_count,
        slack_dm_count: dm_ids.size,
        hall_post_count: hall_ids.size,
        told_in_person_count: told_in_person_ids.size,
        observation_count: observation_ids.size
      }
    end

    def empty_notifications
      {
        total: 0,
        notified_count: 0,
        notified_rate: 0,
        unnotified_count: 0,
        slack_dm_count: 0,
        hall_post_count: 0,
        told_in_person_count: 0,
        observation_count: 0
      }
    end

    def build_certificates
      milestones = base_scope.includes(company_teammate: :person).to_a
      total = milestones.size
      public_count = milestones.count(&:public_profile_published?)

      style_counts = Hash.new(0)
      milestones.each do |milestone|
        style_key = MilestoneCertificates::Context.resolved_style_for(milestone, public_view: false)
        style_counts[style_key] += 1
      end

      styles = style_counts
        .sort_by { |key, count| [-count, key] }
        .map do |key, count|
          meta = MilestoneCertificates::Context.style_for(key)
          StyleRow.new(
            key: key,
            label: meta&.label || key.humanize,
            icon: meta&.icon || "bi-award",
            tone: meta&.tone || "Professional",
            count: count,
            percentage: percentage(count, total)
          )
        end

      views = build_certificate_views
      shares = build_certificate_shares

      {
        total_milestones: total,
        public_count: public_count,
        public_rate: percentage(public_count, total),
        styles: styles,
        views: views,
        shares: shares,
        tracked_quarters_label: @range ? TrackedEvent.quarters_label_for(@range) : "All time"
      }
    end

    def certificate_tracked_events
      TrackedEvent
        .for_organization(@organization)
        .for_subject_type("TeammateMilestone")
        .overlapping(@range)
    end

    def build_certificate_views
      org_milestone_owners = TeammateMilestone
        .joins(:company_teammate)
        .where(teammates: { organization_id: @organization.id })
        .pluck("teammate_milestones.id", "teammates.person_id")
        .to_h

      self_views = 0
      teammate_views = 0
      self_viewer_ids = Set.new
      teammate_viewer_ids = Set.new

      if org_milestone_owners.any?
        visit_scope = PageVisit.where(
          "url LIKE ? OR url LIKE ?",
          "%/teammate_milestones/%/certificate%",
          "%/people/%/milestones/%"
        )
        visit_scope = visit_scope.where(visited_at: @range) if @range

        visit_scope.pluck(:person_id, :url, :visit_count).each do |person_id, url, visit_count|
          match = INTERNAL_CERT_URL_REGEX.match(url.to_s) || PUBLIC_CERT_URL_REGEX.match(url.to_s)
          next unless match

          milestone_id = match[1].to_i
          owner_person_id = org_milestone_owners[milestone_id]
          next unless owner_person_id

          count = visit_count.to_i
          if person_id == owner_person_id
            self_views += count
            self_viewer_ids << person_id
          else
            teammate_views += count
            teammate_viewer_ids << person_id
          end
        end
      end

      anonymous_views = certificate_tracked_events
        .of_type(MilestoneCertificates::EventTracker::ANONYMOUS_VIEW)
        .sum(:count)

      {
        self_views: self_views,
        unique_self_viewers: self_viewer_ids.size,
        teammate_views: teammate_views,
        unique_teammate_viewers: teammate_viewer_ids.size,
        anonymous_views: anonymous_views,
        total_views: self_views + teammate_views + anonymous_views
      }
    end

    def build_certificate_shares
      tracker = MilestoneCertificates::EventTracker
      counts = certificate_tracked_events
        .of_type(tracker::SHARE_EVENT_TYPES)
        .group(:event_type)
        .sum(:count)

      linkedin_post = counts.fetch(tracker::SHARE_LINKEDIN_POST, 0)
      linkedin_profile = counts.fetch(tracker::SHARE_LINKEDIN_PROFILE, 0)
      copy_public_url = counts.fetch(tracker::SHARE_COPY_PUBLIC_URL, 0)
      device_share = counts.fetch(tracker::SHARE_DEVICE, 0)

      {
        linkedin_post: linkedin_post,
        linkedin_profile: linkedin_profile,
        copy_public_url: copy_public_url,
        device_share: device_share,
        total_shares: linkedin_post + linkedin_profile + copy_public_url + device_share
      }
    end

    def abilities_in_motion
      awarded = base_scope.reorder(nil).group("teammate_milestones.ability_id").distinct.count(Arel.sql(AWARD_KEY_SQL))
      goal_teammates = open_goal_teammate_counts_by_ability
      ability_ids = (awarded.keys + goal_teammates.keys).uniq
      return [] if ability_ids.empty?

      abilities = Ability.where(id: ability_ids, company_id: @organization.id).index_by(&:id)

      ability_ids.filter_map do |id|
        next unless abilities[id]

        AbilityMotionRow.new(
          ability: abilities[id],
          goal_teammates_count: goal_teammates.fetch(id, 0),
          awarded_count: awarded.fetch(id, 0)
        )
      end.sort_by { |row| [-row.activity, row.ability.name.downcase] }.first(MOTION_ABILITY_LIMIT)
    end

    def open_goal_teammate_counts_by_ability
      teammate_ids = CompanyTeammate.where(organization: @organization, last_terminated_at: nil).select(:id)
      GoalAssociation
        .joins(:goal)
        .where(associable_type: "Ability")
        .where(associable_id: Ability.where(company_id: @organization.id).select(:id))
        .where(goals: { owner_type: "CompanyTeammate", owner_id: teammate_ids })
        .merge(Goal.incomplete_unarchived)
        .group("goal_associations.associable_id")
        .distinct
        .count("goals.owner_id")
    end

    def top_people(scope, teammate_column)
      rows = scope.reorder(nil).group(teammate_column, "teammate_milestones.ability_id").distinct.count(Arel.sql(AWARD_KEY_SQL))
      return [] if rows.empty?

      by_teammate = Hash.new { |hash, key| hash[key] = {} }
      rows.each { |(teammate_id, ability_id), count| by_teammate[teammate_id][ability_id] = count }

      ranked = by_teammate.map { |teammate_id, counts| [teammate_id, counts.values.sum, counts] }
                          .sort_by { |teammate_id, total, _| [-total, teammate_id] }
                          .first(TOP_PEOPLE_LIMIT)

      teammates = CompanyTeammate.includes(:person).where(id: ranked.map(&:first)).index_by(&:id)
      abilities = Ability.where(id: ranked.flat_map { |_, _, counts| counts.keys }).index_by(&:id)

      ranked.filter_map do |teammate_id, total, counts|
        teammate = teammates[teammate_id]
        next unless teammate

        top_ability_id, top_count = counts.max_by { |ability_id, count| [count, -ability_id] }
        AwarderRow.new(
          person: teammate.person,
          count: total,
          top_ability: abilities[top_ability_id],
          top_ability_count: top_count
        )
      end
    end

    def percentage(part, total)
      return 0 if total.to_i <= 0

      ((part.to_f / total) * 100).round
    end
  end
end
