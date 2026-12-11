# frozen_string_literal: true

module Organizations::SearchHelper
  SEARCH_GROUP_DEFAULT_ORDER = %i[people goals organizations assignments abilities titles positions seats teams departments aspirations documents go_to observations albums].freeze

  def highlight_search_match(text)
    SearchHighlight.html(text, @query)
  end

  def search_group_style(key)
    order = Array(@results && @results[:group_order]).presence || SEARCH_GROUP_DEFAULT_ORDER
    index = order.index(key) || order.index(key.to_sym) || SEARCH_GROUP_DEFAULT_ORDER.index(key.to_sym) || 99
    "order: #{index}"
  end

  def search_goal_owner_name(goal)
    goal.search_owner_name.presence || "—"
  end

  def search_department_cell(record)
    department = record.department
    if department
      link_to(
        department.short_display_name,
        organization_department_path(@organization, department),
        class: 'text-decoration-none'
      )
    else
      content_tag(:span, 'No department', class: 'text-muted')
    end
  end

  def search_clarity_document_snippet(document)
    text = document.blocks.map { |block| block.to_markdown.to_s }.join(" ").squish
    truncate(text.presence || Document.kind_label(document.kind), length: 120)
  end

  def search_clarity_document_albums(document)
    albums = document.clarity_albums.reject(&:archived?)
    return content_tag(:span, "—", class: "text-muted") if albums.empty?

    safe_join(
      albums.map { |album|
        link_to(album.name, organization_clarity_album_path(@organization, album), class: "text-decoration-none")
      },
      ", "
    )
  end

  def search_clarity_document_links(document)
    items = visible_search_clarity_links(document)
    return content_tag(:span, "—", class: "text-muted") if items.empty?

    safe_join(
      items.map { |item|
        link_to(item[:name], item[:path], class: "text-decoration-none")
      },
      ", "
    )
  end

  def visible_search_clarity_links(document)
    document.document_links.filter_map do |link|
      linkable = link.linkable
      next if linkable.blank?
      next unless search_clarity_linkable_visible?(linkable)

      path = search_clarity_linkable_path(linkable)
      name = search_clarity_linkable_name(linkable)
      next if path.blank? || name.blank?

      { name: name, path: path }
    end
  end

  def search_clarity_linkable_visible?(linkable)
    if linkable.is_a?(CompanyTeammate)
      policy(linkable).internal?
    else
      policy(linkable).show?
    end
  rescue Pundit::NotDefinedError
    false
  end

  def search_clarity_linkable_path(linkable)
    case linkable
    when Assignment
      organization_assignment_path(@organization, linkable)
    when Team
      organization_team_path(@organization, linkable)
    when CompanyTeammate
      internal_organization_company_teammate_path(@organization, linkable)
    when Ability
      organization_ability_path(@organization, linkable)
    when Goal
      organization_goal_path(@organization, linkable)
    when Seat
      organization_seat_path(@organization, linkable)
    when Title
      organization_title_path(@organization, linkable)
    when Aspiration
      organization_aspiration_path(@organization, linkable)
    when Department
      organization_department_path(@organization, linkable)
    end
  end

  def search_clarity_linkable_name(linkable)
    case linkable
    when Assignment, Goal
      linkable.title
    when Team, Ability, Aspiration
      linkable.name
    when CompanyTeammate
      linkable.person&.display_name.presence || linkable.person&.full_name
    when Seat
      linkable.display_name
    when Title
      linkable.external_title
    when Department
      linkable.display_name
    end
  end
end
