# frozen_string_literal: true

module ObjectViewHistory
  class Query
    ViewerRow = Struct.new(:person, :last_viewed_at, :visit_count, :viewed_current, keyword_init: true)
    UnreadRow = Struct.new(:teammate, :person, :last_viewed_at, keyword_init: true)

    Result = Struct.new(
      :coverage_at,
      :current_viewers,
      :all_viewers,
      :never_viewed,
      :viewed_earlier,
      keyword_init: true
    )

    def self.call(record:, organization:)
      new(record: record, organization: organization).call
    end

    def initialize(record:, organization:)
      @record = record
      @organization = organization
    end

    def call
      coverage_at = Catalog.coverage_at(@record)
      viewer_rows = viewer_rows_for(coverage_at)
      unread = unread_rows(viewer_rows, coverage_at)

      Result.new(
        coverage_at: coverage_at,
        current_viewers: viewer_rows.select(&:viewed_current),
        all_viewers: viewer_rows,
        never_viewed: unread.fetch(:never_viewed),
        viewed_earlier: unread.fetch(:viewed_earlier)
      )
    end

    private

    def viewer_rows_for(coverage_at)
      visits = matching_visits
      grouped = visits.group_by(&:person_id)
      people = Person.where(id: grouped.keys).index_by(&:id)

      grouped.filter_map do |person_id, person_visits|
        person = people[person_id]
        next if person.blank?

        last_viewed_at = person_visits.map(&:visited_at).compact.max
        visit_count = person_visits.sum { |visit| visit.visit_count.to_i }
        ViewerRow.new(
          person: person,
          last_viewed_at: last_viewed_at,
          visit_count: visit_count,
          viewed_current: last_viewed_at.present? && last_viewed_at >= coverage_at
        )
      end.sort_by { |row| [ row.viewed_current ? 0 : 1, -(row.last_viewed_at || Time.at(0)).to_i ] }
    end

    def matching_visits
      sql = Catalog.candidate_url_sql(@record)
      return [] if sql.blank?

      PageVisit.where(sql, *Catalog.candidate_url_binds(@record)).select do |visit|
        Catalog.counted_visit?(visit.url, @record, @organization)
      end
    end

    def unread_rows(viewer_rows, coverage_at)
      @unread_rows ||= begin
        viewers_by_person_id = viewer_rows.index_by { |row| row.person.id }
        never_viewed = []
        viewed_earlier = []

        employed_teammates.each do |teammate|
          next unless can_show?(teammate)

          viewer = viewers_by_person_id[teammate.person_id]
          if viewer.blank?
            never_viewed << UnreadRow.new(teammate: teammate, person: teammate.person, last_viewed_at: nil)
          elsif viewer.last_viewed_at.blank? || viewer.last_viewed_at < coverage_at
            viewed_earlier << UnreadRow.new(
              teammate: teammate,
              person: teammate.person,
              last_viewed_at: viewer.last_viewed_at
            )
          end
        end

        {
          never_viewed: never_viewed.sort_by { |row| row.person.casual_name.to_s.downcase },
          viewed_earlier: viewed_earlier.sort_by { |row| row.last_viewed_at || Time.at(0) }
        }
      end
    end

    def employed_teammates
      company = @organization.root_company || @organization
      CompanyTeammate.employed
                     .where(organization_id: company.id)
                     .includes(:person, :teams, :employment_tenures)
                     .to_a
    end

    def can_show?(teammate)
      policy_user = Struct.new(:user, :impersonating_teammate).new(teammate, nil)
      Pundit.policy(policy_user, @record)&.show?
    rescue Pundit::NotDefinedError, ArgumentError
      false
    end
  end
end
