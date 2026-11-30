# frozen_string_literal: true

module ClarityLibrary
  # Computes Healthy / Warning / Needs Attention for a Clarity Library document.
  # Time path uses kind-category cadences from Document::KIND_GROUPS.
  # Reaction path: last 3 reactions all negative → demote one level.
  # Worse of the two paths wins. Positive reactions do not reset the calendar.
  class FreshnessStatus
    STATUS_RANK = {
      "healthy" => 0,
      "warning" => 1,
      "needs_attention" => 2
    }.freeze

    RANK_STATUS = STATUS_RANK.invert.freeze

    THRESHOLDS = {
      "daily" => { warning: 60.days, needs_attention: 90.days },
      "stable" => { warning: 6.months, needs_attention: 9.months },
      "historical" => { warning: 1.year, needs_attention: nil }
    }.freeze

    Result = Struct.new(
      :status,
      :time_status,
      :reaction_demotion,
      :anchor_at,
      :category_key,
      keyword_init: true
    )

    def self.call(document, as_of: Time.current, reactions: nil)
      new(document, as_of: as_of, reactions: reactions).call
    end

    def initialize(document, as_of: Time.current, reactions: nil)
      @document = document
      @as_of = as_of
      @reactions = reactions
    end

    def call
      category_key = category_key_for(@document.kind)
      time_status = time_status_for(category_key)
      demotion = reaction_demotion?
      status = demote(time_status, demotion ? 1 : 0)

      Result.new(
        status: status,
        time_status: time_status,
        reaction_demotion: demotion,
        anchor_at: freshness_anchor,
        category_key: category_key
      )
    end

    private

    def category_key_for(kind)
      Document::KIND_GROUPS.each do |group|
        return group[:key] if group[:kinds].include?(kind.to_s)
      end

      "stable"
    end

    def freshness_anchor
      @document.verified_at || @document.published_at || @document.created_at || @as_of
    end

    def time_status_for(category_key)
      thresholds = THRESHOLDS.fetch(category_key)
      age = @as_of - freshness_anchor

      needs = thresholds[:needs_attention]
      return "needs_attention" if needs && age >= needs
      return "warning" if age >= thresholds[:warning]

      "healthy"
    end

    def reaction_demotion?
      recent = recent_reactions.first(3)
      return false if recent.size < 3

      recent.all?(&:negative?)
    end

    def recent_reactions
      return @reactions if @reactions

      @document.document_reactions.newest_first.where("created_at <= ?", @as_of).limit(3).to_a
    end

    def demote(status, steps)
      rank = [STATUS_RANK.fetch(status) + steps, STATUS_RANK.fetch("needs_attention")].min
      RANK_STATUS.fetch(rank)
    end
  end
end
