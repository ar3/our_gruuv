# frozen_string_literal: true

# Within-series switcher for the points Center (directory + catalog / standings / bank / economy).
# My Balance stays a teammate modality page and appears here as a jump.
# Header dropdowns match Inboxes / Huddles / Object × Lens.
module KudosCenterSeriesHeaderHelper
  def kudos_center_series_label
    "#{company_label_plural('kudos_point', 'Kudos Point')} Center"
  end

  def kudos_center_series_open?(organization = current_organization)
    return false unless organization && current_company_teammate

    policy(:kudos).view_dashboard?
  end

  def kudos_center_series_members(organization)
    points_label = company_label_plural("kudos_point", "Kudos Point")
    [
      { key: :directory, label: "Directory", path: organization_kudos_points_center_path(organization), icon: "bi-coin" },
      { key: :rewards_catalog, label: "Rewards Catalog", path: organization_kudos_rewards_rewards_path(organization), icon: "bi-gift" },
      { key: :leaderboard, label: "#{points_label} Leader Board", path: organization_kudos_rewards_leaderboard_path(organization), icon: "bi-trophy" },
      { key: :bank, label: "#{points_label} Bank", path: organization_kudos_rewards_bank_awards_path(organization), icon: "bi-bank" },
      { key: :economy, label: "#{points_label} Economy", path: organization_kudos_rewards_economy_path(organization), icon: "bi-sliders" },
      { key: :my_balance, label: "My Balance", path: kudos_points_organization_company_teammate_path(organization, current_company_teammate), icon: "bi-wallet2" }
    ]
  end

  def kudos_center_series_page?
    kudos_center_series_current_key_for_controller.present?
  end

  def kudos_center_own_balance_page?
    return false unless current_company_teammate
    return false unless controller_path.to_s == "organizations/company_teammates"
    return false unless action_name.to_s == "kudos_points"

    viewed = @selected_teammate || @teammate
    viewed.present? && viewed.id == current_company_teammate.id
  end

  def kudos_center_nav_active?
    kudos_center_series_page? || kudos_center_own_balance_page?
  end

  def kudos_center_series_current_key
    kudos_center_series_current_key_for_controller || :directory
  end

  def kudos_center_series_current_label(organization = current_organization)
    key = kudos_center_series_current_key
    kudos_center_series_members(organization).find { |member| member[:key] == key }&.fetch(:label) || kudos_center_series_label
  end

  def kudos_center_series_menu_items(organization, current_key: kudos_center_series_current_key)
    kudos_center_series_members(organization).map do |member|
      member.merge(current: member[:key] == current_key)
    end
  end

  def kudos_center_series_member_blurb(key)
    points_label = company_label_plural("kudos_point", "Kudos Point")
    {
      rewards_catalog: "Browse rewards you can redeem with #{points_label.downcase}.",
      leaderboard: "See who has earned the most #{points_label.downcase}.",
      bank: "Review bank awards and #{points_label.downcase} grants.",
      economy: "See how #{points_label.downcase} are earned and spent.",
      my_balance: "See your balance, recent activity, and redemptions."
    }.fetch(key.to_sym, "Open this Center page.")
  end

  private

  def kudos_center_series_current_key_for_controller
    case [controller_path.to_s, action_name.to_s]
    when ["organizations/kudos_points_center", "show"] then :directory
    when ["organizations/kudos_rewards/rewards", "index"] then :rewards_catalog
    when ["organizations/kudos_rewards/leaderboard", "show"] then :leaderboard
    when ["organizations/kudos_rewards/bank_awards", "index"] then :bank
    when ["organizations/kudos_rewards/economy", "show"] then :economy
    when ["organizations/kudos_rewards/economy", "edit"] then :economy
    end
  end
end
