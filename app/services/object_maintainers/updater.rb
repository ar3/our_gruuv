# frozen_string_literal: true

module ObjectMaintainers
  class Updater
    def initialize(maintainable:, actor:, maintainer_key:, unrestricted:)
      @maintainable = maintainable
      @actor = actor
      @maintainer_key = maintainer_key.to_s.presence
      @unrestricted = unrestricted
    end

    def call
      organization = MaintainableOrganization.resolve(@maintainable)
      raise ArgumentError, "maintainable has no organization" if organization.blank?

      current = @maintainable.object_maintainer
      if @maintainer_key.blank?
        raise ArgumentError, "maintainer required" unless @unrestricted
        current&.destroy!
        return true
      end

      type, id = ObjectMaintainer.parse_maintainer_key(@maintainer_key)
      raise ArgumentError, "invalid maintainer" if type.blank? || id.blank?

      maintainer = resolve_maintainer(organization, type, id)
      raise ArgumentError, "maintainer not found" if maintainer.blank?

      unless @unrestricted
        if current&.includes_teammate?(@actor) && !ObjectMaintainer.new(maintainer: maintainer).includes_teammate?(@actor)
          # Peers cannot abandon maintainer responsibility; keep current.
          return true
        end
      end

      ObjectMaintainer.transaction do
        if current
          current.update!(maintainer: maintainer, added_by: @actor)
        else
          @maintainable.create_object_maintainer!(maintainer: maintainer, added_by: @actor)
        end
      end

      true
    end

    private

    def resolve_maintainer(organization, type, id)
      case type
      when "CompanyTeammate"
        CompanyTeammate.employed.find_by(id: id, organization: organization)
      when "Team"
        Team.for_company(organization).active.find_by(id: id)
      when "Department"
        Department.for_company(organization).active.find_by(id: id)
      end
    end
  end
end
