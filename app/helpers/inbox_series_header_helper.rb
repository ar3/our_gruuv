# frozen_string_literal: true

# Within-series switcher for Inboxes (GSD, Something Interesting, and role queues).
# Header dropdowns match Object × Lens / Teammate × Modality; tabs vs dropdowns is a later phase.
module InboxSeriesHeaderHelper
  SERIES_LABEL = "Inboxes"

  def inbox_series_open?(organization = current_organization)
    return false unless organization && current_company_teammate

    policy(organization).inboxes?
  end

  def inbox_series_members(organization)
    gsd_label = company_label_for("get_shit_done", "Get Shit Done")
    members = [
      { key: :all, label: "All inboxes", path: organization_inboxes_path(organization), icon: "bi-inboxes" },
      { key: :get_shit_done, label: gsd_label, path: organization_get_shit_done_path(organization), icon: "bi-lightning-charge" },
      { key: :something_interesting, label: "Something Interesting", path: something_interesting_organization_get_shit_done_path(organization), icon: "bi-stars" },
      { key: :coach_inbox, label: "Coach Inbox", path: organization_coach_inbox_path(organization), icon: "bi-inbox" },
      { key: :maap_cleanup_inbox, label: "MAAP Cleanup Inbox", path: organization_maap_cleanup_inbox_path(organization), icon: "bi-clipboard2-check" },
      { key: :milestone_integrity, label: "Milestone Integrity", path: organization_milestone_integrity_inbox_path(organization), icon: "bi-shield-check" },
      { key: :expectations_compliance, label: "Expectations Compliance", path: organization_expectations_compliance_path(organization), icon: "bi-clipboard-check" }
    ]
    if policy(organization).check_ins_health?
      members << { key: :acknowledgement_nudges, label: "Acknowledgement nudges", path: organization_check_ins_acknowledgement_nudges_path(organization), icon: "bi-bell" }
    end
    members
  end

  def inbox_series_page?
    inbox_series_current_key_for_controller.present?
  end

  def inbox_series_current_key
    inbox_series_current_key_for_controller || :all
  end

  def inbox_series_current_label(organization = current_organization)
    key = inbox_series_current_key
    inbox_series_members(organization).find { |member| member[:key] == key }&.fetch(:label) || SERIES_LABEL
  end

  def inbox_series_menu_items(organization, current_key: inbox_series_current_key)
    inbox_series_members(organization).map do |member|
      member.merge(current: member[:key] == current_key)
    end
  end

  def inbox_series_member_blurb(key)
    {
      get_shit_done: "Pending items that need your attention.",
      something_interesting: "Notable activity since you last visited.",
      coach_inbox: "People in your scope who still need encouragement.",
      maap_cleanup_inbox: "Seat, position, required Assignment, and MAAP cleanup that is still open.",
      milestone_integrity: "Awards skipped without co-sign, and awards still awaiting a co-signer.",
      expectations_compliance: "Who has signed their true job description, and who is due.",
      acknowledgement_nudges: "Teammates with unacknowledged finalized check-ins who can be nudged in Slack."
    }.fetch(key.to_sym, "Open this inbox.")
  end

  private

  def inbox_series_current_key_for_controller
    case [controller_path.to_s, action_name.to_s]
    when ["organizations/inboxes", "show"] then :all
    when ["organizations/get_shit_done", "show"] then :get_shit_done
    when ["organizations/get_shit_done", "something_interesting"] then :something_interesting
    when ["organizations/coach_inbox", "show"] then :coach_inbox
    when ["organizations/maap_cleanup_inbox", "show"] then :maap_cleanup_inbox
    when ["organizations/milestone_integrity_inbox", "show"] then :milestone_integrity
    when ["organizations/expectations_compliance", "index"] then :expectations_compliance
    when ["organizations/check_ins_acknowledgement_nudges", "index"] then :acknowledgement_nudges
    end
  end
end

