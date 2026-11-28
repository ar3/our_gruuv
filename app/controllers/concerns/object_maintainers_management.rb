# frozen_string_literal: true

module ObjectMaintainersManagement
  extend ActiveSupport::Concern

  CREATE_MAAP_MAINTAINERS_KEY = ObjectMaintainers::CandidateOptions::CREATE_MAAP_MAINTAINERS_KEY

  def show
    authorize @maintainable, :manage_maintainers?
    load_maintainers_page
    render template: "organizations/object_maintainers/show", layout: "overlay"
  end

  def update
    authorize @maintainable, :manage_maintainers?

    organization = ObjectMaintainers::MaintainableOrganization.resolve(@maintainable)
    maintainer_key = params[:maintainer_key].to_s

    if maintainer_key == CREATE_MAAP_MAINTAINERS_KEY
      result = Teams::CreateTypedTeam.new(
        organization: organization,
        name: params.dig(:maap_maintainers_team, :name),
        member_ids: default_create_member_ids_from_params,
        actor: current_company_teammate,
        team_type: "maap_maintainers"
      ).call

      if result.team.blank?
        flash.now[:alert] = result.errors.to_sentence.presence || "Could not create MAAP Maintainers team."
        load_maintainers_page(selected_key: CREATE_MAAP_MAINTAINERS_KEY)
        @create_team_name = params.dig(:maap_maintainers_team, :name)
        @create_team_member_ids = default_create_member_ids_from_params
        render template: "organizations/object_maintainers/show", layout: "overlay", status: :unprocessable_entity
        return
      end

      maintainer_key = "Team_#{result.team.id}"
    end

    ObjectMaintainers::Updater.new(
      maintainable: @maintainable,
      actor: current_company_teammate,
      maintainer_key: maintainer_key,
      unrestricted: unrestricted_maintainer_admin?
    ).call

    redirect_to maintainable_show_path, notice: "Maintainer was successfully updated."
  end

  private

  def load_maintainers_page(selected_key: nil)
    organization = ObjectMaintainers::MaintainableOrganization.resolve(@maintainable)
    @maintainer_options = ObjectMaintainers::CandidateOptions.call(organization: organization)
    @create_maap_maintainers_key = CREATE_MAAP_MAINTAINERS_KEY
    @selected_maintainer_key = selected_key.presence || @maintainable.maintainer_key
    @can_manage_maintainers = true
    @unrestricted_maintainer_admin = unrestricted_maintainer_admin?
    @actor_is_current_maintainer = @maintainable.maintained_by?(current_company_teammate)
    @maintainable_label = maintainable_label
    @return_url = maintainable_show_path
    @return_text = "Back to #{@maintainable_label}"
    @update_path = maintainers_update_path
    @create_team_member_candidates = CompanyTeammate.employed
      .where(organization: organization)
      .includes(:person, employment_tenures: { position: { title: :department } })
      .joins(:person)
      .order("people.last_name ASC", "people.first_name ASC")
    @create_team_member_ids ||= default_create_member_ids
    @create_team_name ||= suggested_maap_maintainers_team_name(organization)
    @maintainer_team_banner_map = maintainer_team_banner_map(organization)
  end

  def default_create_member_ids_from_params
    ids = Array(params.dig(:maap_maintainers_team, :member_ids)).map(&:to_i).reject(&:zero?)
    ids = default_create_member_ids if ids.empty?
    ids.uniq
  end

  def default_create_member_ids
    ids = [ current_company_teammate.id ]
    maintainer = @maintainable.maintainer
    ids << maintainer.id if maintainer.is_a?(CompanyTeammate)
    ids.uniq
  end

  def suggested_maap_maintainers_team_name(organization)
    label = maintainable_label.to_s.strip
    base = label.present? ? "#{label} Maintainers" : "MAAP Maintainers"
    Teams::UniqueName.call(organization: organization, base: base)
  end

  def maintainer_team_banner_map(organization)
    Team.for_company(organization).active.includes(:department).each_with_object({}) do |team, hash|
      hash["Team_#{team.id}"] = {
        "name" => team.display_name_with_department,
        "url" => organization_team_path(organization, team)
      }
    end
  end

  def unrestricted_maintainer_admin?
    return true if current_person&.admin? || current_person&.og_admin?

    current_company_teammate&.can_manage_maap?
  end
end
