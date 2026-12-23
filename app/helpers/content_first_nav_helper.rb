# frozen_string_literal: true

# Content-first / icon-only alternative chrome: Everyday + Also Menu, place-row Next.
# See Phase 2 nav brief — alternatives get updates before default vertical changes.
module ContentFirstNavHelper
  def content_first_nav_layout?
    current_user_preferences&.alternative_nav_layout?
  end

  def content_first_icon_only?
    current_user_preferences&.icon_only_nav?
  end

  def content_first_org_library_label
    organization_library_label(current_organization)
  end

  def content_first_everyday_menu_items
    return [] unless current_organization && current_person

    items = []

    push_menu_item!(items,
      key: :og_academy,
      label: "OG Academy",
      icon: "bi-mortarboard",
      path: organization_og_academy_path(current_organization),
      allowed: policy(current_organization).show?)

    if current_company_teammate
      push_menu_item!(items,
        key: :one_thing,
        label: one_thing_label_for(current_company_teammate),
        icon: "bi-link-45deg",
        path: organization_company_teammate_one_on_one_link_path(current_organization, current_company_teammate),
        allowed: policy(OneOnOneLink.new(teammate: current_company_teammate)).show?)
    end

    push_menu_item!(items,
      key: :inboxes,
      label: "Inboxes",
      icon: "bi-inboxes",
      path: organization_inboxes_path(current_organization),
      allowed: current_company_teammate.present? && policy(current_organization).inboxes?,
      active_check: -> { inbox_series_page? })

    push_menu_item!(items,
      key: :goals,
      label: "Goals",
      icon: "bi-bullseye",
      path: object_lens_path(current_organization, :goals, :list),
      allowed: object_lens_lens_allowed?(current_organization, :goals, :list))

    push_menu_item!(items,
      key: :observations,
      label: "Observations (OGO)",
      icon: "bi-eye",
      path: object_lens_path(current_organization, :observations, :list),
      allowed: object_lens_lens_allowed?(current_organization, :observations, :list))

    push_menu_item!(items,
      key: :check_ins,
      label: "Check-ins",
      icon: "bi-clipboard-check",
      path: object_lens_path(current_organization, :check_ins, :list),
      allowed: object_lens_lens_allowed?(current_organization, :check_ins, :list))

    push_menu_item!(items,
      key: :assignments,
      label: "Assignments",
      icon: "bi-list-check",
      path: object_lens_path(current_organization, :assignments, :list),
      allowed: object_lens_lens_allowed?(current_organization, :assignments, :list))

    push_menu_item!(items,
      key: :teammates,
      label: "Teammates",
      icon: "bi-people",
      path: organization_employees_path(current_organization),
      allowed: policy(current_organization).show?)

    push_menu_item!(items,
      key: :library,
      label: content_first_org_library_label,
      icon: "bi-journal-richtext",
      path: object_lens_path(current_organization, :clarity_library, :list),
      allowed: object_lens_lens_allowed?(current_organization, :clarity_library, :list))

    items
  end

  def content_first_also_menu_items
    return [] unless current_organization && current_person

    items = []

    if current_company_teammate
      push_menu_item!(items,
        key: :about_me,
        label: "About Me",
        icon: "bi-person",
        path: about_me_organization_company_teammate_path(current_organization, current_company_teammate),
        allowed: policy(current_company_teammate).view_check_ins?)
    end

    push_menu_item!(items,
      key: :og_health,
      label: "OG Health",
      icon: "bi-shield-check",
      path: object_lens_path(current_organization, :overall, :health),
      allowed: object_lens_lens_allowed?(current_organization, :overall, :health))

    push_menu_item!(items,
      key: :insights,
      label: "Insights",
      icon: "bi-graph-up",
      path: organization_insights_path(current_organization),
      allowed: policy(current_company).show?,
      active_check: -> { insights_nav_active? })

    push_menu_item!(items,
      key: :explore_maap,
      label: "Explore MAAP",
      icon: "bi-diagram-3",
      path: organization_maap_hub_path(current_organization),
      allowed: current_organization.present? && policy(current_organization).show?,
      active_check: -> { controller_path == "organizations/maap_hub" })

    push_menu_item!(items,
      key: :huddles,
      label: "Huddles",
      icon: "bi-chat-dots",
      path: organization_huddles_path(current_organization),
      allowed: current_organization.present? && policy(Huddle).show?,
      active_check: -> { huddle_series_page? })

    push_menu_item!(items,
      key: :kudos_center,
      label: kudos_center_series_label,
      icon: "bi-coin",
      path: organization_kudos_points_center_path(current_organization),
      allowed: current_company_teammate.present? && policy(:kudos).view_dashboard?,
      active_check: -> { kudos_center_nav_active? })

    push_menu_item!(items,
      key: :celebrate,
      label: "Celebrate Milestones",
      icon: "bi-trophy",
      path: object_lens_path(current_organization, :milestones, :list),
      allowed: object_lens_lens_allowed?(current_organization, :milestones, :list))

    push_menu_item!(items,
      key: :admin,
      label: "Admin",
      icon: "bi-gear",
      path: organization_admin_directory_path(current_organization),
      allowed: current_organization.present? && policy(current_organization).show?,
      active_check: -> { admin_nav_active? })

    push_menu_item!(items,
      key: :sitemap,
      label: "Sitemap",
      icon: "bi-map",
      path: organization_sitemap_path(current_organization),
      allowed: policy(current_organization).show?)

    items
  end

  # Object/lens-aware "Likely Next" chips for the place row (Phase 2 B lean-in).
  def content_first_next_links(limit: 2)
    return [] unless current_organization

    candidates = []
    object_key, lens_key = content_first_current_object_lens
    if object_key && lens_key
      object_lens_available_lenses(current_organization, object_key).each do |lens|
        next if lens == lens_key

        path = object_lens_path(current_organization, object_key, lens)
        next if path.blank?

        candidates << {
          label: "#{object_lens_object_label(object_key)} · #{object_lens_lens_label(lens)}",
          path: path
        }
      end

      object_lens_available_objects(current_organization).each do |object|
        key = object[:key]
        next if key == object_key

        path = object_lens_path_for_object_change(
          current_organization,
          current_object: object_key,
          current_lens: lens_key,
          new_object: key
        )
        next if path.blank?

        resolved = object_lens_resolve_lens(current_organization, key, lens_key)
        candidates << {
          label: "#{object[:label]} · #{object_lens_lens_label(resolved)}",
          path: path
        }
      end
    else
      content_first_everyday_menu_items.each do |item|
        candidates << { label: item[:label], path: item[:path] }
      end
    end

    content_first_unique_place_links(candidates, limit: limit)
  end

  # Recent chips: exclude current page and any path already shown in Likely Next.
  def content_first_recent_links(limit: 2, exclude_paths: [])
    return [] unless current_person

    excluded = Array(exclude_paths)
    candidates = sidebar_recent_page_visits.map do |visit|
      { label: visit.page_title.presence || "Recent", path: visit.url }
    end

    content_first_unique_place_links(candidates, limit: limit, exclude_paths: excluded)
  end

  def content_first_menu_item_active?(item)
    return false if item.blank?
    return item[:active_check].call if item[:active_check]
    return false if item[:path].blank?

    nav_item_active?(item[:path])
  end

  private

  def push_menu_item!(items, key:, label:, icon:, path:, allowed:, active_check: nil)
    return unless allowed
    return if path.blank?

    items << { key: key, label: label, icon: icon, path: path, active_check: active_check }.compact
  end

  def content_first_path_key(path_or_url)
    raw = path_or_url.to_s.strip
    return "" if raw.blank?

    path = begin
      uri = URI.parse(raw)
      (uri.path.presence || raw.split("?", 2).first).to_s
    rescue URI::InvalidURIError
      raw.split("?", 2).first.to_s
    end
    path.chomp("/")
  end

  def content_first_current_path_key
    content_first_path_key(request.path)
  end

  def content_first_unique_place_links(candidates, limit:, exclude_paths: [])
    seen = Array(exclude_paths).map { |path| content_first_path_key(path) }
    seen << content_first_current_path_key
    seen = seen.reject(&:blank?).uniq

    links = []
    candidates.each do |candidate|
      path = candidate[:path]
      next if path.blank?

      key = content_first_path_key(path)
      next if key.blank? || seen.include?(key)

      seen << key
      links << candidate
      break if links.size >= limit
    end
    links
  end

  # Best-effort map from current request → Object × Lens coordinates.
  def content_first_current_object_lens
    path = controller_path.to_s
    action = action_name.to_s

    case path
    when "organizations/goals"
      [:goals, :list]
    when "organizations/goals_health"
      [:goals, :health]
    when "organizations/insights"
      case action
      when "goals" then [:goals, :insights]
      when "observations" then [:observations, :insights]
      when "abilities" then [:abilities, :insights]
      when "assignments" then [:assignments, :insights]
      when "milestones" then [:milestones, :insights]
      when "clarity_library" then [:clarity_library, :insights]
      when "values" then [:values, :insights]
      when "og_scorecard" then [:overall, :insights]
      when "seats" then [:seats, :insights]
      when "seats_titles_positions" then [:position, :insights]
      when "teams" then [:teams, :insights]
      when "departments" then [:departments, :insights]
      when "check_ins_progress" then [:check_ins, :insights]
      when "who_is_doing_what" then [:teammates, :insights]
      else
        [nil, nil]
      end
    when "organizations/observations"
      [:observations, :list]
    when "organizations/observations_health"
      [:observations, :health]
    when "organizations/assignments"
      [:assignments, :list]
    when "organizations/assignments_health"
      [:assignments, :health]
    when "organizations/abilities"
      [:abilities, :list]
    when "organizations/abilities_health"
      [:abilities, :health]
    when "organizations/clarity_documents", "organizations/clarity_albums"
      [:clarity_library, :list]
    when "organizations/clarity_library_health"
      [:clarity_library, :health]
    when "organizations/protect_flow"
      [:overall, :health]
    when "organizations/sitemap"
      [:overall, :directory]
    when "organizations/celebrate_milestones"
      [:milestones, :list]
    when "organizations/milestones_health"
      [:milestones, :health]
    when "organizations/employees"
      [:teammates, :list]
    when "organizations/teammates_health"
      [:teammates, :health]
    when "organizations/check_ins"
      [:check_ins, :list]
    when "organizations/check_ins_health"
      [:check_ins, :health]
    when "organizations/positions"
      [:position, :list]
    when "organizations/positions_health"
      [:position, :health]
    when "organizations/seats"
      [:seats, :list]
    when "organizations/seats_health"
      [:seats, :health]
    when "organizations/teams"
      [:teams, :list]
    when "organizations/teams_health"
      [:teams, :health]
    when "organizations/departments"
      [:departments, :list]
    when "organizations/departments_health"
      [:departments, :health]
    when "organizations/aspirations"
      [:values, :list]
    when "organizations/values_health"
      [:values, :health]
    else
      [nil, nil]
    end
  end
end
