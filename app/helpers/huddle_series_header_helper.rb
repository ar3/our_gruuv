# frozen_string_literal: true

# Within-series switcher for Huddles (directory + participation lists + review).
# Header dropdowns match Inboxes / Object × Lens; tabs vs dropdowns is a later phase.
module HuddleSeriesHeaderHelper
  SERIES_LABEL = "Huddles"

  def huddle_series_open?(organization = current_organization)
    return false unless organization && current_person

    policy(Huddle).show?
  end

  def huddle_series_members(organization)
    [
      { key: :all, label: "All Huddles", path: organization_huddles_path(organization), icon: "bi-chat-dots" },
      { key: :my_huddles, label: "My Huddles", path: my_huddles_path, icon: "bi-person" },
      { key: :todays_huddles, label: "Today's Huddles", path: huddles_path, icon: "bi-calendar-event" },
      { key: :huddles_review, label: "Huddles Review", path: huddles_review_organization_path(organization), icon: "bi-graph-up" }
    ]
  end

  def huddle_series_page?
    huddle_series_current_key_for_controller.present?
  end

  def huddle_series_current_key
    huddle_series_current_key_for_controller || :all
  end

  def huddle_series_current_label(organization = current_organization)
    key = huddle_series_current_key
    huddle_series_members(organization).find { |member| member[:key] == key }&.fetch(:label) || SERIES_LABEL
  end

  def huddle_series_menu_items(organization, current_key: huddle_series_current_key)
    huddle_series_members(organization).map do |member|
      member.merge(current: member[:key] == current_key)
    end
  end

  def huddle_series_member_blurb(key)
    {
      my_huddles: "Huddles you participate in, including past sessions.",
      todays_huddles: "Huddles scheduled for today, plus quick start for your teams.",
      huddles_review: "Organization review of huddle participation and outcomes."
    }.fetch(key.to_sym, "Open this huddle page.")
  end

  private

  def huddle_series_current_key_for_controller
    case [controller_path.to_s, action_name.to_s]
    when ["organizations/huddles", "show"] then :all
    when ["huddles", "my_huddles"] then :my_huddles
    when ["huddles", "index"] then :todays_huddles
    when ["organizations", "huddles_review"] then :huddles_review
    end
  end
end
