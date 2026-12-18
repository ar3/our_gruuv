# frozen_string_literal: true

class Organizations::CompanyTeammates::AbilityMilestoneCalibrationsController < Organizations::OrganizationNamespaceBaseController
  include Organizations::AssignsViewableTeammates

  helper Organizations::CompanyTeammatesHelper
  helper AbilityMilestoneCalibrationHelper

  before_action :authenticate_person!
  before_action :set_teammate
  before_action :ensure_calibration!
  before_action :authorize_calibration!
  after_action :verify_authorized

  helper_method :view_role, :can_award?

  def show
    assign_viewable_teammates_context!(selected_teammate: @teammate)
    @items = @calibration.rateable_items.includes(:ability)
    @ready_items = @calibration.pending_award_items.includes(:ability)
    @awaiting_cosign_items = @calibration.awaiting_cosign_items
    @history_items = @calibration.history_items
    @entry_counts = AbilityMilestoneCalibrationAbilitiesCatalog.entry_counts(
      teammate: @teammate,
      organization: organization
    )
    @sources_by_ability_id = @entry_counts[:rows].index_by { |row| row[:ability_id] }
      .transform_values { |row| row[:sources] }
    load_skipped_calibration_earned!
    load_recent_observations_for_items!
    @can_award = can_award?
    @calibration_award_form = flash[:calibration_award_form]&.with_indifferent_access
    if @can_award && current_company_teammate
      @cosign_candidate_groups_by_ability_id = {}
      @ready_items.each do |item|
        next if item.ability.blank?

        @cosign_candidate_groups_by_ability_id[item.ability_id] = MilestoneAwards::CosignCandidatesQuery.call(
          organization: organization,
          recipient: @teammate,
          awarder: current_company_teammate,
          ability: item.ability,
          official_level: [item.manager_rating, item.employee_rating].compact.max.to_i.clamp(1, 5)
        )
      end
    end
  end

  def update
    unless rating_side_editable?
      redirect_to ability_milestone_calibration_organization_company_teammate_path(organization, @teammate),
                  alert: 'You cannot edit ratings for this side right now.'
      return
    end

    item = @calibration.items.find(params.require(:item_id))
    if item.awarded_positive?
      redirect_to ability_milestone_calibration_organization_company_teammate_path(organization, @teammate),
                  alert: 'That ability already has a milestone earned.'
      return
    end

    raw = params[:rating]
    raise ArgumentError, 'Choose a Milestone (0-5).' if raw.nil? || raw.to_s.strip == ''

    value = Integer(raw)
    raise ArgumentError, 'Each rating must be Milestone 0 through 5.' unless (0..5).cover?(value)

    item.assign_side_rating!(role: view_role, value: value)

    other_casual =
      if view_role == :employee
        @teammate.active_employment_tenure&.manager_teammate&.person&.casual_name.presence || 'their manager'
      else
        @teammate.person.casual_name
      end
    notice =
      if item.ready_for_review?
        "#{item.ability.display_name}: both ratings are in. Ready to submit certification."
      elsif item.other_rated_for?(view_role)
        "#{item.ability.display_name}: your rating is saved. Waiting on #{other_casual}."
      else
        "#{item.ability.display_name}: rating saved."
      end

    redirect_to ability_milestone_calibration_organization_company_teammate_path(
                  organization, @teammate, anchor: "calibration-item-#{item.id}"
                ),
                notice: notice
  rescue ArgumentError, ActiveRecord::RecordNotFound => e
    redirect_to ability_milestone_calibration_organization_company_teammate_path(organization, @teammate),
                alert: e.message
  end

  def review
    redirect_to ability_milestone_calibration_organization_company_teammate_path(organization, @teammate)
  end

  def award
    authorize @calibration, :award?

    item = @calibration.items.find(params[:item_id])
    level = params.require(:official_milestone_level)

    result = AbilityMilestoneCalibrationAwardService.call(
      item: item,
      official_level: level,
      certifying_teammate: current_company_teammate,
      created_by_person: current_person,
      organization: organization,
      certification_note: params[:certification_note],
      awarder_typed_name: params[:awarder_typed_name],
      skip_cosign: params[:skip_cosign],
      cosign_invitee_ids: params[:cosign_invitee_ids]
    )

    if result.ok?
      AbilityMilestoneCalibrationEnsureService.call(teammate: @teammate, organization: organization)
      award = MilestoneAward.find_by(ability_milestone_calibration_item_id: item.id)
      if award&.pending_cosign?
        redirect_to organization_teammate_ability_milestone_award_path(
                      organization, award.teammate, award.ability, award
                    ),
                    notice: 'Co-sign requested. Calibration milestones stay pending until a co-signer signs.'
      elsif (primary = award&.primary_teammate_milestone)
        redirect_to certificate_organization_teammate_milestone_path(organization, primary, from: 'calibration'),
                    notice: award_notice(item.ability, level.to_i)
      else
        redirect_to ability_milestone_calibration_organization_company_teammate_path(
                      organization, @teammate, anchor: "calibration-history-#{item.id}"
                    ),
                    notice: award_notice(item.ability, level.to_i)
      end
    else
      flash[:calibration_award_form] = {
        "item_id" => item.id,
        "official_milestone_level" => params[:official_milestone_level],
        "certification_note" => params[:certification_note],
        "awarder_typed_name" => params[:awarder_typed_name],
        "skip_cosign" => params[:skip_cosign],
        "cosign_invitee_ids" => Array(params[:cosign_invitee_ids]).reject(&:blank?)
      }
      redirect_to ability_milestone_calibration_organization_company_teammate_path(
                    organization, @teammate, anchor: "calibration-item-#{item.id}"
                  ),
                  alert: result.error.to_s
    end
  end

  def reopen
    authorize @calibration, :reopen?

    result = AbilityMilestoneCalibrationEnsureService.reopen_m0_for_rating!(
      calibration: @calibration,
      organization: organization
    )

    if result.ok?
      redirect_to ability_milestone_calibration_organization_company_teammate_path(organization, @teammate),
                  notice: 'Remaining milestone-0 abilities are open for another rating pass.'
    else
      redirect_to ability_milestone_calibration_organization_company_teammate_path(organization, @teammate),
                  alert: result.error.to_s
    end
  end

  private

  def set_teammate
    resolved_id = resolve_teammate_route_id(params[:id])
    @teammate = organization.teammates.find_by(id: resolved_id)
    return if @teammate

    redirect_to organization_path(organization),
                alert: "Unable to find teammate record in #{organization.name}"
  end

  def ensure_calibration!
    return if performed?

    result = AbilityMilestoneCalibrationEnsureService.call(teammate: @teammate, organization: organization)
    unless result.ok?
      redirect_to my_growth_abilities_organization_company_teammate_path(organization, @teammate),
                  alert: result.error.to_s
      return
    end

    @calibration = result.value
  end

  def authorize_calibration!
    return if performed?

    authorize @calibration
  end

  def view_role
    return :employee if current_company_teammate&.id == @teammate.id

    :manager
  end

  def can_award?
    AbilityMilestoneCalibrationPolicy.new(pundit_user, @calibration).award?
  end

  def rating_side_editable?
    view_role == :employee || can_award? || CompanyTeammatePolicy.new(pundit_user, @teammate).manager?
  end

  def award_notice(ability, level)
    if level.positive?
      "#{ability.display_name}: Milestone #{level} earned."
    else
      "#{ability.display_name} left at Milestone 0 (still needs calibration until Milestone 1-5 is recognized and certified)."
    end
  end

  # Catalog Abilities that already have milestones without a completed/awaiting calibration row.
  def load_skipped_calibration_earned!
    calibrated_ids = (
      @history_items.map(&:ability_id) + @awaiting_cosign_items.map(&:ability_id)
    ).to_set

    rows = Array(@entry_counts[:rows]).select do |row|
      row[:highest_awarded].to_i >= 1 && !calibrated_ids.include?(row[:ability_id])
    end
    ability_ids = rows.map { |row| row[:ability_id] }
    milestones_by_ability = @teammate.teammate_milestones
      .effective
      .where(ability_id: ability_ids)
      .includes(:certifying_teammate, :ability)
      .group_by(&:ability_id)
      .transform_values { |milestones| milestones.max_by { |m| [m.milestone_level.to_i, m.attained_at || Time.at(0)] } }

    @skipped_calibration_earned = rows.filter_map do |row|
      milestone = milestones_by_ability[row[:ability_id]]
      next if milestone.blank?

      {
        ability: row[:ability],
        milestone: milestone,
        highest_awarded: row[:highest_awarded].to_i
      }
    end.sort_by { |row| row[:ability].display_name.to_s.downcase }
  end

  def load_recent_observations_for_items!
    @recent_observations_by_ability_id = Hash.new { |h, k| h[k] = [] }
    @observation_total_by_ability_id = Hash.new(0)

    ability_ids = @items.map(&:ability_id).uniq
    return if ability_ids.empty?

    limit = AbilityMilestoneCalibrationHelper::RECENT_OGOS_LIMIT
    all_recent = []

    ability_ids.each do |ability_id|
      relation = ObservationsQuery.new(
        organization,
        {
          observee_ids: [@teammate.id],
          rateable_type: 'Ability',
          rateable_id: ability_id,
          include_viewer_drafts: true
        },
        current_person: current_person
      ).call
        .joins(:observation_ratings)
        .where(observation_ratings: { rateable_type: 'Ability', rateable_id: ability_id })
        .distinct

      @observation_total_by_ability_id[ability_id] =
        relation.unscope(:order).count('DISTINCT observations.id')
      recent = relation
        .includes(:observer, :observation_ratings, observed_teammates: :person)
        .order(observed_at: :desc)
        .limit(limit)
        .to_a
      @recent_observations_by_ability_id[ability_id] = recent
      all_recent.concat(recent)
    end

    preload_rateables_for_observations(all_recent)
  end
end
