# frozen_string_literal: true

module Teams
  class UniqueName
    def self.call(organization:, base:)
      new(organization: organization, base: base).call
    end

    def initialize(organization:, base:)
      @organization = organization
      @base = base.to_s.strip
    end

    def call
      base = @base.presence || "Team"
      existing = Team.for_company(@organization).pluck(:name).to_set
      return base unless existing.include?(base)

      n = 2
      loop do
        candidate = "#{base} (#{n})"
        return candidate unless existing.include?(candidate)

        n += 1
      end
    end
  end
end
