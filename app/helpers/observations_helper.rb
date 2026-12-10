module ObservationsHelper
  PUBLIC_PRIVACY_QUICK_FILTER = %w[public_to_company public_to_world].freeze
  PRIVATE_PRIVACY_QUICK_FILTER = %w[
    observer_only
    observed_only
    managers_only
    observed_and_managers
  ].freeze
  PRIVACY_QUICK_FILTER_CUSTOM_TOOLTIP =
    "Privacy must be set in Customize View".freeze

  # Returns observations visible to the given person within the organization
  # Uses ObservationVisibilityQuery to respect privacy levels, drafts, and access rules
  def visible_observations_for_person(person, organization)
    return Observation.none unless person.present? && organization.present?
    
    visibility_query = ObservationVisibilityQuery.new(person, organization)
    visibility_query.visible_observations
  end

  # :all / :public / :private when filters match a neat preset; :custom otherwise.
  def observation_privacy_quick_filter_selection(filters)
    levels = Array(filters && filters[:privacy]).map(&:to_s).reject(&:blank?).uniq.sort
    return :all if levels.empty?
    return :public if levels == PUBLIC_PRIVACY_QUICK_FILTER.sort
    return :private if levels == PRIVATE_PRIVACY_QUICK_FILTER.sort

    :custom
  end

  def observation_privacy_quick_filter_path(organization, selection)
    path_params = params.except(:controller, :action, :page, :privacy, :organization_id, :id).permit!.to_h
    case selection.to_sym
    when :public
      path_params[:privacy] = PUBLIC_PRIVACY_QUICK_FILTER
    when :private
      path_params[:privacy] = PRIVATE_PRIVACY_QUICK_FILTER
    when :all
      path_params.delete("privacy")
      path_params.delete(:privacy)
    else
      raise ArgumentError, "Unknown privacy quick filter selection: #{selection}"
    end

    organization_observations_path(organization, path_params)
  end

  def observation_index_footer_path(organization, overrides = {})
    path_params = params.except(:controller, :action, :page, :organization_id, :id).permit!.to_h
    overrides.each do |key, value|
      if value.nil?
        path_params.delete(key)
        path_params.delete(key.to_s)
      else
        path_params[key] = value
      end
    end
    organization_observations_path(organization, path_params)
  end

  def observation_draft_quick_filter_selection(filters)
    value = filters && (filters[:draft] || filters["draft"])
    return :drafts if value.to_s == "true"
    return :published if value.to_s == "false"

    :all
  end

  def observation_draft_quick_filter_path(organization, selection)
    case selection.to_sym
    when :drafts
      observation_index_footer_path(organization, draft: true)
    when :published
      observation_index_footer_path(organization, draft: false)
    when :all
      observation_index_footer_path(organization, draft: nil)
    else
      raise ArgumentError, "Unknown draft quick filter selection: #{selection}"
    end
  end

  def observation_sort_field_options
    [
      ["Observed date", "observed_at"],
      ["Ratings count", "ratings_count"],
      ["Story", "story"]
    ]
  end

  def observation_sort_field_label(field)
    observation_sort_field_options.find { |_label, value| value == field.to_s }&.first || "Observed date"
  end

  def observation_sort_field_path(organization, field)
    direction = @current_direction.presence || default_observation_sort_direction(field)
    observation_index_footer_path(organization, sort: field, direction: direction)
  end

  def default_observation_sort_direction(field)
    field.to_s == "story" ? "asc" : "desc"
  end

  def observation_direction_toggle_path(organization)
    next_direction = @current_direction.to_s == "asc" ? "desc" : "asc"
    observation_index_footer_path(organization, sort: @current_sort_field, direction: next_direction)
  end

  def observation_direction_outcome_label(field, direction)
    case field.to_s
    when "story"
      direction.to_s == "desc" ? "Z to A" : "A to Z"
    when "ratings_count"
      direction.to_s == "asc" ? "Fewest first" : "Most first"
    else
      direction.to_s == "asc" ? "Oldest first" : "Newest first"
    end
  end

  def observation_direction_toggle_label
    next_direction = @current_direction.to_s == "asc" ? "desc" : "asc"
    "Sort #{observation_direction_outcome_label(@current_sort_field, next_direction)}"
  end

  def observation_view_options
    [
      ["Table", "table"],
      ["Cards", "cards"],
      ["List", "list"],
      ["Large list", "large_list"],
      ["Social wall", "wall"]
    ]
  end

  def observation_view_label(view)
    observation_view_options.find { |_label, value| value == view.to_s }&.first || view.to_s.humanize
  end

  def observation_spotlight_options
    [
      ["Overview", "overview"],
      ["My Journal", "my_journal"],
      ["Team Wins", "team_wins"],
      ["This Week", "this_week"],
      ["Feedback Health", "feedback_health"],
      ["Most Observed", "most_observed"],
      ["No Spotlight", "none"]
    ]
  end

  def observation_spotlight_label(spotlight)
    observation_spotlight_options.find { |_label, value| value == spotlight.to_s }&.first || spotlight.to_s.humanize
  end

  def observation_customize_view_section_nav_links
    [
      { id: "choose-preset", label: "Choose Preset", icon: "bi-check-circle", primary: true },
      { id: "filters", label: "Filters", icon: "bi-funnel", primary: true },
      { id: "order", label: "Order", icon: "bi-sort-down", primary: true },
      { id: "appearance", label: "How They Appear", icon: "bi-layout-text-window", primary: true },
      { id: "spotlight", label: "Spotlight", icon: "bi-eye", primary: true }
    ]
  end

  def available_observation_presets_with_permissions(organization, current_company_teammate)
    presets = []
    
    # Kudos preset - available to all
    presets << {
      name: 'Kudos',
      value: 'kudos',
      available: true,
      permission_required: nil,
      tooltip: nil
    }
    
    presets
  end

  def observation_visibility_reason(observation, current_person, organization)
    return "Cannot view: No current person" unless current_person.present?
    
    person = current_person
    company = observation.company
    
    # Check if person has an active teammate in the observation's company
    has_active_teammate = person.active_teammates.exists?(organization: company)
    
    # If observer doesn't have an active teammate, only allow published public_to_world observations
    unless has_active_teammate
      if observation.published? && observation.privacy_level == 'public_to_world'
        return "You can view this because it's published and public_to_world (you don't have an active teammate in this company)"
      else
        return "Cannot view: You don't have an active teammate in this company (only public_to_world published observations are visible)"
      end
    end
    
    # Draft observations: only the observer can see them
    if observation.draft?
      if person == observation.observer
        return "You can view this because you are the observer and it's a draft"
      else
        return "Cannot view: This is a draft and you are not the observer"
      end
    end
    
    # Observer is always allowed for published observations
    if person == observation.observer
      return "You can view this because you are the observer"
    end
    
    # Check privacy level
    case observation.privacy_level
    when 'observer_only'
      "Cannot view: This is observer_only (journal) and you are not the observer"
    when 'observed_only'
      visibility_query = ObservationVisibilityQuery.new(person, company)
      if visibility_query.send(:user_in_observees?, observation)
        "You can view this because you are one of the observed people (observed_only)"
      else
        "Cannot view: This is observed_only and you are not the observer or one of the observed"
      end
    when 'managers_only'
      visibility_query = ObservationVisibilityQuery.new(person, company)
      if visibility_query.send(:user_in_management_hierarchy?, observation)
        "You can view this because you are in the management hierarchy of one of the observed (managers_only)"
      elsif visibility_query.send(:user_can_manage_employment?)
        "You can view this because you have can_manage_employment permission (managers_only)"
      else
        "Cannot view: This is managers_only and you are not the observer, a manager, or have can_manage_employment"
      end
    when 'observed_and_managers'
      visibility_query = ObservationVisibilityQuery.new(person, company)
      reasons = []
      if visibility_query.send(:user_in_observees?, observation)
        reasons << "you are one of the observed"
      end
      if visibility_query.send(:user_in_management_hierarchy?, observation)
        reasons << "you are in the management hierarchy"
      end
      if visibility_query.send(:user_can_manage_employment?)
        reasons << "you have can_manage_employment permission"
      end
      if reasons.any?
        "You can view this because #{reasons.join(' and ')} (observed_and_managers)"
      else
        "Cannot view: This is observed_and_managers and you are not the observer, observed, manager, or have can_manage_employment"
      end
    when 'public_to_company'
      "You can view this because it's public_to_company and you have an active teammate in this company"
    when 'public_to_world'
      "You can view this because it's public_to_world (visible to everyone)"
    else
      "Cannot view: Unknown privacy level"
    end
  end

  def observation_type_icon(observation_type)
    case observation_type.to_s
    when 'kudos'
      'bi-trophy'
    when 'feedback'
      'bi-chat-left-text'
    when 'quick_note'
      'bi-sticky'
    else # 'generic'
      'bi-eye'
    end
  end

  def feedback_expectation_mismatch?(observation)
    Observations::FeedbackExpectation.mismatch?(observation)
  end

  def show_feedback_expectation_banner?(observation, current_person)
    return false unless observation.present? && current_person.present?
    return false unless current_person == observation.observer
    return false if observation.soft_deleted?

    feedback_expectation_mismatch?(observation)
  end

  def observation_type_name(observation_type)
    case observation_type.to_s
    when 'kudos'
      'Kudos'
    when 'feedback'
      'Feedback'
    when 'quick_note'
      'Quick Note'
    else # 'generic'
      'Observation'
    end
  end

  def privacy_level_display_text(observation)
    return 'only you, because draft' if observation.draft?

    observee_names = observation.observed_teammates.map { |t| t.person.casual_name }
    
    # Get direct manager names (level 0 only) for all observees (deduplicated)
    manager_names = []
    observation.observed_teammates.each do |teammate|
      managers = ManagerialHierarchyQuery.new(person: teammate.person, organization: observation.company).call
      # Filter to only include direct managers (level 0)
      direct_managers = managers.select { |m| m[:level] == 0 }
      direct_managers.each do |manager_info|
        manager_name = manager_info[:name]
        manager_names << manager_name unless manager_names.include?(manager_name)
      end
    end
    
    case observation.privacy_level
    when 'observer_only'
      '🔒 Just for me (Journal)'
    when 'observed_only'
      if observee_names.any?
        "👤 Just Observees: #{observee_names.join(', ')}"
      else
        '👤 Just for their eyes only'
      end
    when 'managers_only'
      if manager_names.any?
        "👔 Just Managers: #{manager_names.join(', ')}"
      else
        '👔 Just for their manager\'s eyes only'
      end
    when 'observed_and_managers'
      parts = []
      parts << observee_names.join(', ') if observee_names.any?
      parts << manager_names.join(', ') if manager_names.any?
      if parts.any?
        "👥 #{parts.join(' AND ')}"
      else
        '👥 Observees and Managers'
      end
    when 'public_to_company'
      "🏢 Public to #{observation.company.name}"
    when 'public_to_world'
      '🌍 Public to world'
    else
      observation.privacy_level.humanize
    end
  end

  def observation_date_text(observation)
    created_date = observation.created_at.to_date
    published_date = observation.published_at&.to_date
    
    if observation.draft?
      "draft created on #{observation.created_at.strftime('%m/%d/%y')}"
    elsif published_date && created_date == published_date
      "published on #{observation.published_at.strftime('%m/%d/%y')}"
    elsif published_date
      "created on #{observation.created_at.strftime('%m/%d/%y')} and published on #{observation.published_at.strftime('%m/%d/%y')}"
    else
      "created on #{observation.created_at.strftime('%m/%d/%y')}"
    end
  end

  # True only for never-hired observers (no CompanyTeammate for the company at all).
  # Terminated teammates are still teammates — no External badge.
  def observation_observer_external?(observation)
    person = observation&.observer
    company = observation&.company
    return false if person.blank? || company.blank?

    if person.company_teammates.loaded?
      person.company_teammates.none? { |t| t.organization_id == company.id }
    else
      !person.company_teammates.exists?(organization_id: company.id)
    end
  end

  def observation_external_observer_badge(observation)
    return nil unless observation_observer_external?(observation)

    tag.span(
      'External',
      class: 'badge rounded-pill text-bg-secondary ms-1 align-middle',
      title: 'Observer has never been a teammate of this organization'
    )
  end

  # Name + optional External badge for company UI surfaces.
  # Teammate observers (incl. terminated) → teammate page; never-hired → external-person page.
  def observation_observer_attribution(observation, name: :casual_name, organization: nil)
    person = observation&.observer
    return ''.html_safe if person.blank?

    org = organization || @organization || observation.company
    label = person.public_send(name)
    if org
      if observation_observer_external?(observation)
        label = link_to(label, organization_external_person_path(org, person), class: 'text-decoration-none')
      else
        teammate = observation_observer_teammate_for(observation, org)
        if teammate
          label = link_to(label, organization_company_teammate_path(org, teammate), class: 'text-decoration-none')
        end
      end
    end

    badge = observation_external_observer_badge(observation)
    badge ? safe_join([label, badge], ' ') : label
  end

  def observation_observer_teammate_for(observation, organization)
    person = observation&.observer
    return nil if person.blank? || organization.blank?

    if person.company_teammates.loaded?
      teammates = person.company_teammates.select { |t| t.organization_id == organization.id }
      teammates.find { |t| t.last_terminated_at.nil? } || teammates.first
    else
      person.active_teammates.find_by(organization_id: organization.id) ||
        person.company_teammates.find_by(organization_id: organization.id)
    end
  end

  def observation_observee_name_links(observation, organization = nil)
    org = organization || @organization || observation.company
    links = observation.observed_teammates.map do |teammate|
      link_to(
        teammate.person.casual_name,
        organization_company_teammate_path(org, teammate),
        class: 'text-decoration-none'
      )
    end
    safe_join(links, ', ')
  end

  def other_managers_popover_content(other_manager_names)
    return '' if other_manager_names.empty?
    
    list_items = other_manager_names.map { |name| "<li>#{ERB::Util.html_escape(name)}</li>" }.join
    "The following may not be notified, but they'll be able to view this:<ul class='mb-0 mt-1'>#{list_items}</ul>".html_safe
  end

  # Internal (authenticated) path for a rateable (Assignment, Ability, or Aspiration).
  # Used when linking to the resource from observation copy (e.g. nudge sentence).
  def internal_rateable_path(organization, rateable)
    case rateable
    when Ability
      organization_ability_path(organization, rateable)
    when Assignment
      organization_assignment_path(organization, rateable)
    when Aspiration
      organization_aspiration_path(organization, rateable)
    else
      '#'
    end
  end

  # Root send attempts for OGO show (excludes thread replies and edit/update rows).
  def observation_root_notification_attempts(notifications, type:)
    notifications
      .where(notification_type: type)
      .where(original_message_id: nil)
      .order(created_at: :desc)
      .reject { |n| observation_notification_thread_reply?(n) }
  end

  def observation_notification_thread_reply?(notification)
    flag = notification.metadata&.dig('is_thread_reply')
    flag == true || flag.to_s == 'true'
  end

  def observation_notification_destination_label(notification)
    case notification.notification_type
    when 'observation_channel'
      observation_channel_notification_destination(notification)
    when 'observation_dm'
      observation_dm_notification_destination(notification)
    else
      'Slack'
    end
  end

  def observation_notification_status_phrase(status)
    case status
    when 'sent_successfully' then 'Sent to'
    when 'send_failed' then 'Tried to send to'
    when 'preparing_to_send' then 'Sending to'
    else 'Notification for'
    end
  end

  def observation_notification_status_icon_class(status)
    case status
    when 'sent_successfully' then 'bi-check-circle text-success'
    when 'send_failed' then 'bi-x-circle text-danger'
    when 'preparing_to_send' then 'bi-hourglass-split text-warning'
    else 'bi-question-circle text-muted'
    end
  end

  def observation_channel_notification_destination(notification)
    org_id = notification.metadata&.dig('organization_id')
    org = Organization.find_by(id: org_id) if org_id.present?
    return 'kudos channel' unless org

    channel_id = notification.metadata&.dig('channel')
    channel = org.third_party_objects.slack_channels.find_by(third_party_id: channel_id) if channel_id.present?
    if channel
      "#{org.display_name} - #{channel.display_name}"
    else
      org.display_name
    end
  end

  def observation_dm_notification_destination(notification)
    ids = Array(notification.metadata&.dig('teammate_ids')).map(&:to_i).reject(&:zero?)
    if ids.any?
      people = CompanyTeammate.where(id: ids).includes(:person).map { |t| t.person.casual_name }.compact
      return people.to_sentence if people.any?
    end

    channel = notification.metadata&.dig('channel')
    return "Slack DM (#{channel})" if channel.present?

    'private Slack DM'
  end

  def transcript_draft_audience_phrase(observation)
    observee_names = observation.observed_teammates.filter_map { |teammate| teammate.person&.casual_name }
    names = (observee_names + transcript_draft_direct_manager_names(observation)).uniq
    return "the people who should see it" if names.empty?

    names.to_sentence
  end

  def transcript_draft_quiet_label(observation)
    "Publish for #{transcript_draft_audience_phrase(observation)}. Don't notify anyone."
  end

  def transcript_draft_channel_name(observation)
    observation.company&.kudos_channel&.display_name
  end

  def transcript_draft_channel_label(observation)
    company_name = observation.company&.name.presence || "the company"
    channel_name = transcript_draft_channel_name(observation).presence || "the company channel"
    "Publish to #{company_name} and post it in #{channel_name} as-is."
  end

  def transcript_draft_quiet_blocked_reason(observation)
    return "Only the observer can publish this observation." unless policy(observation).publish?
    if observation.observees.empty?
      return "Add at least one observee before publishing. Team shout-outs stay draft-only until people are selected."
    end

    nil
  end

  def transcript_draft_channel_blocked_reason(observation)
    return "Only the observer can publish this observation." unless policy(observation).publish?
    if observation.observees.empty?
      return "Add at least one observee before publishing. Team shout-outs stay draft-only until people are selected."
    end
    if observation.has_negative_ratings?
      return "A concerning rating stays with the people who should see it, so this cannot go in the company channel."
    end
    return "No company channel is set up yet." if transcript_draft_channel_name(observation).blank?

    nil
  end

  def transcript_draft_direct_manager_names(observation)
    names = []
    observation.observed_teammates.each do |teammate|
      next unless teammate.person

      ManagerialHierarchyQuery.new(person: teammate.person, organization: observation.company).call.each do |info|
        next unless info[:level] == 0

        person = Person.find_by(id: info[:person_id])
        name = person&.casual_name.presence || info[:name]
        names << name if name.present? && names.exclude?(name)
      end
    end
    names
  end
end

