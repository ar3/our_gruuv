class Organizations::TeammateMilestonesController < Organizations::OrganizationNamespaceBaseController
  before_action :set_teammate, only: [:new, :create]
  before_action :set_ability, only: [:new, :create]
  before_action :set_teammate_milestone, only: [
    :show, :certificate, :save_certificate_style, :track_certificate_event, :publish, :unpublish, :publish_to_public_profile, :unpublish_from_public_profile,
    :notify_recipient, :mark_told_in_person, :start_announcing_observation, :post_to_hall
  ]
  after_action :verify_authorized

  def new
    authorize TeammateMilestone, :new?
    
    # Load teammate if selected
    if @teammate
      active_tenure = @teammate.active_employment_tenure
      
      @teammate_display = {
        teammate: @teammate,
        name: @teammate.person.display_name,
        casual_name: @teammate.person.casual_name,
        manager: @teammate.current_manager&.display_name,
        external_title: active_tenure&.position&.title&.external_title
      }
    end
    
    # Load ability if selected
    if @ability && @teammate
      @ability_data = load_ability_data(@ability, @teammate)
      @evidence = load_evidence(@teammate, @ability)
      # Load eligible viewers for privacy selection
      @eligible_viewers = eligible_viewers_for_milestone(@teammate)
      @cosign_candidate_groups = MilestoneAwards::CosignCandidatesQuery.call(
        organization: organization,
        recipient: @teammate,
        awarder: current_company_teammate,
        ability: @ability,
        official_level: (@teammate.teammate_milestones.where(ability: @ability).maximum(:milestone_level) || 0) + 1
      )
    end
  end

  def select_teammate
    authorize TeammateMilestone, :new?
    
    @eligible_teammates = load_eligible_teammates
    
    # Set return URL and text for overlay
    @return_url = params[:return_url] || new_organization_teammate_milestone_path(organization)
    @return_text = params[:return_text] || 'Back to Award Milestone'
    
    render layout: 'overlay'
  end

  def select_ability
    authorize TeammateMilestone, :new?
    
    @teammate = CompanyTeammate.where(organization: organization).find_by(id: params[:teammate_id])
    unless @teammate
      redirect_to new_organization_teammate_milestone_path(organization), alert: 'Teammate not found.'
      return
    end
    
    @abilities_data = load_abilities_for_teammate(@teammate)
    
    # Set return URL and text for overlay
    @return_url = params[:return_url] || new_organization_teammate_milestone_path(organization, teammate_id: @teammate.id)
    @return_text = params[:return_text] || 'Back to Award Milestone'
    
    render layout: 'overlay'
  end

  def create
    authorize TeammateMilestone, :create?
    
    unless @teammate && @ability && params[:milestone_level].present?
      redirect_to new_organization_teammate_milestone_path(organization), 
                  alert: 'Please select a teammate, ability, and milestone level.'
      return
    end
    
    milestone_level = params[:milestone_level].to_i
    
    # Validate milestone level
    unless (1..5).include?(milestone_level)
      redirect_to new_organization_teammate_milestone_path(organization, 
                                                          teammate_id: @teammate.id, 
                                                          ability_id: @ability.id),
                  alert: 'Invalid milestone level.'
      return
    end

    skip_cosign = ActiveModel::Type::Boolean.new.cast(params[:skip_cosign])
    result = MilestoneAwards::CreateService.call(
      teammate: @teammate,
      ability: @ability,
      official_level: milestone_level,
      certifying_teammate: current_company_teammate,
      created_by_person: current_person,
      organization: organization,
      source: :normal,
      awarder_typed_name: params[:awarder_typed_name],
      skip_cosign: skip_cosign,
      cosign_invitee_ids: params[:cosign_invitee_ids],
      certification_note: params[:certification_note],
      privacy_level: params[:privacy_level] || 'private'
    )

    unless result.ok?
      redirect_to new_organization_teammate_milestone_path(
                    organization,
                    teammate_id: @teammate.id,
                    ability_id: @ability.id
                  ),
                  alert: result.error.to_s
      return
    end

    award = result.value
    if award.pending_cosign?
      redirect_to organization_teammate_ability_milestone_award_path(
                    organization, award.teammate, award.ability, award
                  ),
                  notice: 'Co-sign requested. This milestone stays pending until a co-signer signs.'
      return
    end

    teammate_milestone = award.primary_teammate_milestone
    redirect_to certificate_organization_teammate_milestone_path(organization, teammate_milestone),
                notice: award.skipped_cosign? ? 'Milestone awarded without co-sign (flagged for moderation).' : 'Milestone awarded successfully!'
  end

  def certificate
    authorize @teammate_milestone, :certificate?

    @certificate = MilestoneCertificates::Context.new(
      milestone: @teammate_milestone,
      public_view: false,
      visible_to: ->(m) { policy(m).show? }
    )
    @ready_action = params[:then].presence_in(MilestoneCertificates::Context::SHARE_THENS)
    @ready_action = nil unless @teammate_milestone.public_profile_published?
    @return_to_calibration = params[:from] == 'calibration'
  end

  # "default=1" makes the style the recipient's default and lets this milestone follow it.
  def track_certificate_event
    authorize @teammate_milestone, :show?

    tracked = MilestoneCertificates::EventTracker.track_share_action(
      teammate_milestone: @teammate_milestone,
      action: params[:event_action],
      actor_person: current_person
    )
    head(tracked ? :accepted : :unprocessable_entity)
  end

  def save_certificate_style
    authorize @teammate_milestone, :save_certificate_style?

    style = params[:style].to_s
    unless MilestoneCertificates::Context::STYLE_KEYS.include?(style)
      respond_to do |format|
        format.json { render json: { error: 'Unknown certificate style' }, status: :unprocessable_entity }
        format.html { redirect_to certificate_organization_teammate_milestone_path(organization, @teammate_milestone), alert: 'Unknown certificate style.' }
      end
      return
    end

    saved_as_default = params[:default].to_s == '1'
    TeammateMilestone.transaction do
      if saved_as_default
        @teammate_milestone.teammate.person.update!(default_certificate_style: style)
        @teammate_milestone.update!(certificate_style: nil)
      else
        @teammate_milestone.update!(certificate_style: style)
      end
    end

    label = MilestoneCertificates::Context.style_for(style).label
    message = saved_as_default ? "#{label} is now your default for all certificates." : "Saved #{label} for this certificate."
    respond_to do |format|
      format.json { render json: { style: style, default: saved_as_default, message: message } }
      format.html { redirect_to certificate_organization_teammate_milestone_path(organization, @teammate_milestone), notice: message }
    end
  end

  def show
    authorize @teammate_milestone

    @observable_moment = ObservableMoment.find_by(momentable: @teammate_milestone)

    # Find assignments that require at least this milestone level
    assignment_abilities = AssignmentAbility
      .joins(:assignment)
      .where(ability: @teammate_milestone.ability)
      .where('milestone_level <= ?', @teammate_milestone.milestone_level)
      .where(assignments: { company: organization.self_and_descendants })
      .includes(:assignment)
      .distinct

    @required_assignments = assignment_abilities.map do |assignment_ability|
      {
        assignment: assignment_ability.assignment,
        milestone_level: assignment_ability.milestone_level
      }
    end

    # Find positions that require at least this milestone level (direct position milestones)
    position_abilities = PositionAbility
      .joins(:position)
      .joins('INNER JOIN titles ON titles.id = positions.title_id')
      .where(ability: @teammate_milestone.ability)
      .where('position_abilities.milestone_level <= ?', @teammate_milestone.milestone_level)
      .where(titles: { company_id: organization.self_and_descendants.map(&:id) })
      .includes(:position)
      .distinct

    @required_positions = position_abilities.map do |position_ability|
      {
        position: position_ability.position,
        milestone_level: position_ability.milestone_level
      }
    end

    # Timeline: observations (where certified teammate is observee, visible to current user, with a rating for this ability) + milestone awards, chronological
    certified_teammate = @teammate_milestone.teammate
    page_ability = @teammate_milestone.ability
    visibility_query = ObservationVisibilityQuery.new(current_person, organization)
    visible_observations = visibility_query.visible_observations
    observations_about_teammate = visible_observations
      .joins(:observees)
      .where(observees: { teammate_id: certified_teammate.id })
      .joins(:observation_ratings)
      .where(observation_ratings: { rateable_type: 'Ability', rateable_id: page_ability.id })
      .distinct
      .includes(:observer, { observed_teammates: :person }, :observation_ratings, :notifications)
      .order(observed_at: :asc)
    milestone_awards = certified_teammate.teammate_milestones
      .includes(:ability, :certifying_teammate)
      .order(attained_at: :asc)

    timeline_entries = []
    observations_about_teammate.each do |o|
      timeline_entries << { type: :observation, date: o.observed_at, record: o }
    end
    milestone_awards.each do |m|
      timeline_entries << { type: :milestone, date: m.attained_at, record: m }
    end
    @timeline_entries = timeline_entries.sort_by { |e| e[:date] }

    @other_ability_milestones = TeammateMilestone.effective
      .where(teammate_id: @teammate_milestone.teammate_id, ability_id: @teammate_milestone.ability_id)
      .where.not(id: @teammate_milestone.id)
      .order(:milestone_level)
      .select { |m| policy(m).show? }

    preload_rateables_for_observations(observations_about_teammate)
  end

  def publish
    authorize @teammate_milestone, :publish?
    
    @teammate_milestone.update!(
      published_at: Time.current,
      published_by_teammate_id: current_company_teammate.id
    )
    
    redirect_to organization_teammate_milestone_path(organization, @teammate_milestone),
                notice: 'Milestone published to company celebration page!'
  end

  def unpublish
    authorize @teammate_milestone, :unpublish?
    
    @teammate_milestone.update!(
      published_at: nil,
      published_by_teammate_id: nil
    )
    
    redirect_to organization_teammate_milestone_path(organization, @teammate_milestone),
                notice: 'Milestone unpublished from company celebration page.'
  end

  def publish_to_public_profile
    authorize @teammate_milestone, :publish_to_public_profile?
    
    @teammate_milestone.update!(
      public_profile_published_at: Time.current
    ) unless @teammate_milestone.public_profile_published?

    if params[:return_to] == 'certificate'
      then_action = params[:then].presence_in(MilestoneCertificates::Context::SHARE_THENS)
      redirect_to certificate_organization_teammate_milestone_path(organization, @teammate_milestone, then: then_action),
                  notice: 'Your certificate is public. One more click finishes sharing.'
    else
      redirect_to organization_teammate_milestone_path(organization, @teammate_milestone),
                  notice: 'Milestone published to your public profile!'
    end
  end

  def unpublish_from_public_profile
    authorize @teammate_milestone, :unpublish_from_public_profile?

    @teammate_milestone.update!(public_profile_published_at: nil)

    redirect_to organization_teammate_milestone_path(organization, @teammate_milestone),
                notice: 'Milestone is private again. Its public certificate link no longer works.'
  end

  def notify_recipient
    authorize @teammate_milestone, :notify_recipient?

    result = MilestoneAnnouncements::NotifyRecipientService.call(
      teammate_milestone: @teammate_milestone,
      sent_by: current_company_teammate
    )
    casual = @teammate_milestone.teammate.person.casual_name
    redirect_to_announcements result.ok? ? { notice: "#{casual} got a Slack message with their certificate." } : { alert: "Could not notify #{casual}: #{result.error}" }
  end

  def mark_told_in_person
    authorize @teammate_milestone, :mark_told_in_person?

    MilestoneAnnouncements::MarkToldInPersonService.call(
      teammate_milestone: @teammate_milestone,
      told_by: current_company_teammate
    )
    redirect_to_announcements notice: 'Marked as told in person.'
  end

  def start_announcing_observation
    authorize @teammate_milestone, :start_announcing_observation?

    moment = @teammate_milestone.observable_moment
    unless moment
      result = ObservableMoments::CreateAbilityMilestoneMomentService.call(
        teammate_milestone: @teammate_milestone,
        created_by: current_person
      )
      unless result.ok?
        redirect_to_announcements alert: "Could not start an observation: #{result.error}"
        return
      end
      moment = result.value
    end

    redirect_to new_organization_observation_path(organization, observable_moment_id: moment.id)
  end

  def post_to_hall
    authorize @teammate_milestone, :post_to_hall?

    publish_to_company = ActiveModel::Type::Boolean.new.cast(params[:publish_to_company])
    if publish_to_company && !@teammate_milestone.published?
      authorize @teammate_milestone, :publish?
    end

    result = MilestoneAnnouncements::PostToHallService.call(
      teammate_milestone: @teammate_milestone,
      posted_by: current_company_teammate,
      publish_to_company: publish_to_company
    )
    redirect_to_announcements result.ok? ? { notice: 'Posted to the Milestone Attainment Hall.' } : { alert: "Could not post to the Milestone Attainment Hall: #{result.error}" }
  end

  def bulk_mark_told_in_person
    authorize TeammateMilestone, :new?

    ids = Array(params[:teammate_milestone_ids]).map(&:to_i)
    count = 0
    TeammateMilestone.where(id: ids).find_each do |milestone|
      next unless policy(milestone).mark_told_in_person?

      count += 1 if MilestoneAnnouncements::MarkToldInPersonService.call(
        teammate_milestone: milestone,
        told_by: current_company_teammate
      ).ok?
    end

    notice = count.zero? ? 'No milestones were marked.' : "Marked #{count} #{'milestone'.pluralize(count)} as told in person."
    redirect_to organization_get_shit_done_path(organization, open: 'silentMilestonesSection'), notice: notice
  end

  def customize_view
    authorize TeammateMilestone, :new?

    # Load current state from params
    query = MilestonesQuery.new(organization, params, current_person: current_person)

    @current_filters = query.current_filters
    @current_sort = query.current_sort_field
    @current_direction = query.current_direction
    @current_view = query.current_view
    @current_spotlight = query.current_spotlight
    @current_attained = query.current_attained
    @current_timeframe = query.current_timeframe

    # Preserve current params for return URL
    return_params = params.except(:controller, :action, :page).permit!.to_h
    @return_url = celebrate_milestones_organization_path(organization, return_params)
    @return_text = "Back to Celebrate Milestones"

    render layout: 'overlay'
  end

  def update_view
    authorize TeammateMilestone, :new?
    
    # Build redirect URL with all view customization params
    redirect_params = params.except(:controller, :action, :utf8, :_method, :commit).permit!.to_h
    redirect_to celebrate_milestones_organization_path(organization, redirect_params),
                notice: 'View updated successfully.'
  end

  private

  def set_teammate
    @teammate = CompanyTeammate.where(organization: organization).find_by(id: params[:teammate_id]) if params[:teammate_id].present?
  end

  def set_ability
    @ability = organization.abilities.find_by(id: params[:ability_id]) if params[:ability_id].present?
  end

  def set_teammate_milestone
    @teammate_milestone = TeammateMilestone.find(params[:id])
  end

  def redirect_to_announcements(flash_options)
    redirect_to organization_teammate_milestone_path(organization, @teammate_milestone, anchor: 'milestone-announcements'),
                **flash_options
  end

  def load_eligible_teammates
    TeammateMilestoneRecipientEligibilityQuery.new(
      awarding_teammate: current_company_teammate,
      organization: organization
    ).eligible_teammates
  end

  def load_abilities_for_teammate(teammate)
    abilities_data = []
    
    # Get all assignment tenures (including ended) for this teammate
    all_tenures = AssignmentTenure
      .where(company_teammate: teammate)
      .joins(:assignment)
      .where(assignments: { company: organization.self_and_descendants })
      .includes(assignment: :assignment_abilities)
    
    # Collect all unique abilities from assignment tenures
    ability_ids = Set.new
    all_tenures.each do |tenure|
      tenure.assignment.assignment_abilities.each do |assignment_ability|
        ability_ids.add(assignment_ability.ability_id)
      end
    end
    
    # Also include abilities from current position's required assignments and direct position milestones
    active_tenure = teammate.active_employment_tenure

    if active_tenure&.position
      active_tenure.position.required_assignments.includes(assignment: :assignment_abilities).each do |position_assignment|
        position_assignment.assignment.assignment_abilities.each do |assignment_ability|
          ability_ids.add(assignment_ability.ability_id)
        end
      end
      active_tenure.position.position_abilities.pluck(:ability_id).each { |id| ability_ids.add(id) }
    end
    
    # Load all abilities with their data
    Ability.unarchived.where(id: ability_ids.to_a, company: organization)
          .includes(:assignment_abilities)
          .order(:name)
          .each do |ability|
      # Get teammate's current milestone for this ability
      teammate_milestone = teammate.teammate_milestones.find_by(ability: ability)
      current_milestone = teammate_milestone&.milestone_level || 0
      
      # Get required milestones from assignments
      required_milestones = []
      all_tenures.each do |tenure|
        assignment_ability = tenure.assignment.assignment_abilities.find_by(ability: ability)
        if assignment_ability
          required_milestones << {
            assignment: tenure.assignment,
            milestone_level: assignment_ability.milestone_level
          }
        end
      end
      
      # Also check position's required assignments and direct position milestones
      if active_tenure&.position
        position = active_tenure.position
        position.required_assignments.includes(assignment: :assignment_abilities).each do |position_assignment|
          assignment_ability = position_assignment.assignment.assignment_abilities.find_by(ability: ability)
          if assignment_ability
            unless required_milestones.any? { |rm| rm[:assignment] && rm[:assignment].id == position_assignment.assignment.id }
              required_milestones << {
                assignment: position_assignment.assignment,
                milestone_level: assignment_ability.milestone_level
              }
            end
          end
        end
        position.position_abilities.where(ability: ability).each do |position_ability|
          required_milestones << {
            assignment: nil,
            position: position,
            milestone_level: position_ability.milestone_level
          }
        end
      end

      abilities_data << {
        ability: ability,
        current_milestone: current_milestone,
        required_milestones: required_milestones
      }
    end
    
    abilities_data
  end

  def load_ability_data(ability, teammate)
    teammate_milestone = teammate.teammate_milestones.find_by(ability: ability)
    current_milestone = teammate_milestone&.milestone_level || 0
    
    # Get all assignments that require this ability
    assignment_tenures = AssignmentTenure
      .where(company_teammate: teammate)
      .joins(assignment: :assignment_abilities)
      .where(assignment_abilities: { ability: ability })
      .where(assignments: { company: organization.self_and_descendants })
      .includes(assignment: :assignment_abilities)
    
    required_assignments = []
    assignment_tenures.each do |tenure|
      assignment_ability = tenure.assignment.assignment_abilities.find_by(ability: ability)
      if assignment_ability
        required_assignments << {
          assignment: tenure.assignment,
          milestone_level: assignment_ability.milestone_level
        }
      end
    end
    
    # Also check position's required assignments and direct position milestones
    active_tenure = teammate.active_employment_tenure

    if active_tenure&.position
      position = active_tenure.position
      position.required_assignments.includes(assignment: :assignment_abilities).each do |position_assignment|
        assignment_ability = position_assignment.assignment.assignment_abilities.find_by(ability: ability)
        if assignment_ability
          unless required_assignments.any? { |ra| ra[:assignment].id == position_assignment.assignment.id }
            required_assignments << {
              assignment: position_assignment.assignment,
              milestone_level: assignment_ability.milestone_level
            }
          end
        end
      end
      position.position_abilities.where(ability: ability).each do |position_ability|
        required_assignments << {
          assignment: nil,
          position: position,
          milestone_level: position_ability.milestone_level
        }
      end
    end

    {
      ability: ability,
      current_milestone: current_milestone,
      awarded_milestone: teammate_milestone,
      required_assignments: required_assignments
    }
  end

  def load_evidence(teammate, ability)
    evidence = {
      observations: [],
      assignment_check_ins: []
    }
    
    # Get observations where chosen teammate is observer OR observed, and current teammate can view
    all_observations = Observation.where(company: organization)
                                  .includes(:observer, :observed_teammates)
                                  .order(observed_at: :desc)
    
    visibility_query = ObservationVisibilityQuery.new(current_person, organization)
    
    visible_observations = all_observations.select do |obs|
      # Check if teammate is observer or observed
      is_observer_or_observed = obs.observer_id == teammate.person_id ||
                                obs.observed_teammates.any? { |ot| ot.id == teammate.id }
      
      if is_observer_or_observed
        # Check if current teammate can view using ObservationVisibilityQuery
        visibility_query.visible_to?(obs)
      else
        false
      end
    end
    
    evidence[:observations] = visible_observations.first(10)
    
    # Get most recent assignment check-in for assignments that require this ability
    assignment_ids = AssignmentAbility
      .where(ability: ability)
      .joins(:assignment)
      .where(assignments: { company: organization.self_and_descendants })
      .pluck(:assignment_id)
    
    if assignment_ids.any?
      evidence[:assignment_check_ins] = AssignmentCheckIn
        .where(company_teammate: teammate, assignment_id: assignment_ids)
        .closed
        .order(official_check_in_completed_at: :desc)
        .limit(5)
        .includes(:assignment)
    end
    
    evidence
  end

  def eligible_viewers_for_milestone(teammate)
    viewers = []
    
    # Add the employee (receiver)
    viewers << {
      person: teammate.person,
      role: 'Employee (Milestone Recipient)'
    }
    
    # Add managers in the hierarchy
    managers = ManagerialHierarchyQuery.new(
      person: teammate.person,
      organization: organization
    ).call
    
    managers.each do |manager|
      viewers << {
        person: Person.find(manager[:person_id]),
        role: "Manager (Level #{manager[:level]})"
      }
    end
    
    # Add people with manage_employment permission in the organization
    employment_managers = CompanyTeammate.where(organization: organization)
                                  .where(can_manage_employment: true, last_terminated_at: nil)
                                  .includes(:person)
    
    employment_managers.each do |manager_teammate|
      # Don't duplicate if already in managers list
      next if managers.any? { |m| m[:person_id] == manager_teammate.person_id }
      next if manager_teammate.person_id == teammate.person_id
      
      viewers << {
        person: manager_teammate.person,
        role: 'Has Manage Employment Permission'
      }
    end
    
    viewers.uniq { |v| v[:person].id }
  end
end

