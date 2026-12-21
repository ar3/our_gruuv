# frozen_string_literal: true

module MilestoneCertificates
  # Shared facts for the internal and public certificate pages of one TeammateMilestone.
  # `visible_to` decides which sibling milestones a viewer may see; on the public page
  # only milestones the recipient published to their public profile are listed or linked.
  class Context
    SHARE_THENS = %w[copy linkedin_post linkedin_profile device_share].freeze

    Style = Struct.new(:key, :label, :icon, :tone, keyword_init: true)
    STYLES = [
      Style.new(key: "classic", label: "Classic", icon: "bi-award", tone: "Professional"),
      Style.new(key: "photo", label: "With photo", icon: "bi-person-square", tone: "Professional"),
      Style.new(key: "minimal", label: "Minimal", icon: "bi-layout-text-sidebar", tone: "Professional"),
      Style.new(key: "confetti", label: "Confetti", icon: "bi-balloon", tone: "Fun"),
      Style.new(key: "sticker", label: "Sticker", icon: "bi-stars", tone: "Fun"),
      Style.new(key: "arcade", label: "Level Up", icon: "bi-controller", tone: "Fun"),
      Style.new(key: "trophy", label: "Trophy", icon: "bi-trophy", tone: "Fun"),
      Style.new(key: "diploma", label: "Diploma", icon: "bi-mortarboard", tone: "Professional")
    ].freeze
    STYLE_KEYS = STYLES.map(&:key).freeze
    DEFAULT_STYLE = "classic"
    PHOTO_STYLE = "photo"

    # The milestone's own choice, then the recipient's default, then Classic.
    # Photos never appear on public pages, so a saved photo style falls back there.
    def self.resolved_style_for(milestone, public_view: false)
      style = [milestone.certificate_style, milestone.teammate&.person&.default_certificate_style]
        .find { |key| STYLE_KEYS.include?(key) } || DEFAULT_STYLE
      public_view && style == PHOTO_STYLE ? DEFAULT_STYLE : style
    end

    def self.style_for(key)
      STYLES.find { |style| style.key == key }
    end

    def resolved_style
      self.class.resolved_style_for(milestone, public_view: public_view?)
    end

    attr_reader :milestone

    def initialize(milestone:, public_view:, visible_to: ->(_m) { true })
      @milestone = milestone
      @public_view = public_view
      @visible_to = visible_to
    end

    def public_view?
      @public_view
    end

    def recipient_person
      milestone.teammate.person
    end

    def ability
      milestone.ability
    end

    def issuer_name
      company = ability.company || milestone.teammate.organization
      company.display_name.presence || company.name
    end

    def certificate_name
      "#{ability.name} — #{milestone.milestone_level_display}"
    end

    def credential_id
      "OG-M-#{milestone.id}"
    end

    def award
      milestone.milestone_award
    end

    def cosigner_person
      award&.cosigned? ? award.cosigning_teammate&.person : nil
    end

    def cosigned_at
      award&.cosigner_signed_at if cosigner_person
    end

    def cosigner_reason
      award&.cosigner_reason if cosigner_person
    end

    # The recipient has not chosen a public photo style yet, so photos stay internal.
    def photo_allowed?
      !public_view?
    end

    def skipped_cosign?
      award.present? && award.skipped_cosign?
    end

    def siblings
      @siblings ||= TeammateMilestone.effective
        .where(teammate_id: milestone.teammate_id, ability_id: milestone.ability_id)
        .where.not(id: milestone.id)
        .includes(certifying_teammate: :person)
        .order(:milestone_level)
        .to_a
    end

    # Other milestones listed in the subtle "also earned" area.
    def listed_siblings
      @listed_siblings ||= siblings.select { |m| listable?(m) }
    end

    def higher_milestone
      @higher_milestone ||= siblings.select { |m| m.milestone_level > milestone.milestone_level }
        .max_by(&:milestone_level)
    end

    def higher_milestone_public?
      higher_milestone&.public_profile_published?
    end

    def higher_milestone_visible?
      higher_milestone.present? && @visible_to.call(higher_milestone)
    end

    private

    def listable?(sibling)
      return sibling.public_profile_published? if public_view?

      @visible_to.call(sibling)
    end
  end
end
