# frozen_string_literal: true

module Teams
  class CreateLibraryCoOwners
    def initialize(organization:, name:, member_ids:, actor:)
      @organization = organization
      @name = name
      @member_ids = member_ids
      @actor = actor
    end

    def call
      CreateTypedTeam.new(
        organization: @organization,
        name: @name,
        member_ids: @member_ids,
        actor: @actor,
        team_type: "library_co_owners"
      ).call
    end
  end
end
