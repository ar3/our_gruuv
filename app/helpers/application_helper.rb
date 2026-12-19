module ApplicationHelper
  include HuddleConstants
  include Pagy::Frontend
  include TerminologyHelper
  include TeammateSwitcherHelper
  include TeammateModalityHeaderHelper
  include InboxSeriesHeaderHelper
  include HuddleSeriesHeaderHelper
  include KudosCenterSeriesHeaderHelper
  include InsightsSeriesHeaderHelper
  include CheckInHelper
  include CheckInsListHelper
  include CompanyLabelHelper
  include PositionsHelper
  include GoalsHelper
  include GroupAvatarHelper
  include AssociableGoalsHelper
  include TeamAssignmentNeedsHelper
  include TeamsIndexHelper
  include OgCandidateIdentityHelper

  # User-facing Clarity Library name in chrome / sitemap / titles (Object×Lens stays short "Library").
  def organization_library_label(organization = current_organization)
    "#{organization&.name.presence || 'Organization'} Library"
  end

  # For +*_organization_company_teammate_path(organization, teammate)+ — pass this as the teammate
  # segment so links to your own hub use +/company_teammates/me/+ (portable when sharing with yourself).
  def teammate_route_param(teammate)
    return teammate if teammate.blank?
    if current_company_teammate.present? && teammate.respond_to?(:id) && teammate.id == current_company_teammate.id
      "me"
    else
      teammate
    end
  end

  # Color helper methods for consistent UI
  def rating_color(rating)
    return 'secondary' unless rating
    HuddleConstants::RATING_COLORS[rating.to_i] || 'secondary'
  end

  def nat_20_color(score)
    return 'secondary' unless score
    score = score.to_f
    
    # Find the matching range in the NAT_20_COLORS constant
    HuddleConstants::NAT_20_COLORS.find { |range, color| range.include?(score) }&.last || 'secondary'
  end

  def feedback_participation_color(submitted_count, total_count)
    return 'light' if total_count.zero?
    
    percentage = (submitted_count.to_f / total_count * 100).round(0)
    
    # Find the matching range in the FEEDBACK_PARTICIPATION_COLORS constant
    HuddleConstants::FEEDBACK_PARTICIPATION_COLORS.find { |range, color| range.include?(percentage) }&.last || 'light'
  end

  def status_color(status)
    HuddleConstants::STATUS_COLORS[status.to_s.downcase] || 'secondary'
  end

  def feedback_color(type)
    HuddleConstants::FEEDBACK_COLORS[type.to_s.downcase] || 'info'
  end

  # Consult OG entry on entity show pages: solid primary when never run; outline reflects terminal signal when run.
  def maap_clarity_review_button_class(run)
    if run.blank?
      'btn btn-primary'
    elsif run.status.in?(%w[pending processing])
      'btn btn-outline-secondary'
    elsif run.status == 'failed'
      'btn btn-outline-danger'
    elsif run.status == 'completed'
      case run.clarity_rating
      when 'green' then 'btn btn-outline-success'
      when 'yellow' then 'btn btn-outline-warning'
      when 'red' then 'btn btn-outline-danger'
      else 'btn btn-outline-secondary'
      end
    else
      'btn btn-outline-secondary'
    end
  end

  def conflict_style_color(style)
    HuddleConstants::CONFLICT_STYLE_COLORS[style] || 'secondary'
  end

  # Helper for badge classes
  def badge_class(color)
    "badge bg-#{color}"
  end

  def text_class(color)
    "text-#{color}"
  end

  # Helper for rating badges
  def rating_badge(rating, show_number = true)
    color = rating_color(rating)
    content = show_number ? rating : ''
    content_tag(:span, content, class: badge_class(color))
  end

  # S.E.E. 20 (Sync – Execute – Evolve) tooltip shown on hover of "S.E.E. 20" text
  SEE_20_TOOLTIP_TITLE = "Don't just meet; Sync – Execute – and Evolve"

  def see_20_tooltip_title
    SEE_20_TOOLTIP_TITLE
  end

  # Renders "S.E.E. 20" with Bootstrap tooltip
  def see_20_label_with_tooltip
    content_tag(:span, "S.E.E. 20", data: { bs_toggle: "tooltip", bs_placement: "top" }, title: see_20_tooltip_title)
  end

  # Helper for S.E.E. 20 score badges (method name kept for backward compatibility)
  def nat_20_badge(score, show_number = true)
    color = nat_20_color(score)
    content = show_number ? score : ''
    content_tag(:span, content, class: badge_class(color))
  end

  # Helper for feedback participation badges
  def feedback_participation_badge(submitted_count, total_count, show_text = true)
    color = feedback_participation_color(submitted_count, total_count)
    content = show_text ? "#{submitted_count} of #{total_count}" : ''
    content_tag(:span, content, class: badge_class(color))
  end

  # Helper for status badges
  def status_badge(status, text = nil)
    color = status_color(status)
    content = text || status.to_s.titleize
    content_tag(:span, content, class: badge_class(color))
  end

  # Helper for feedback badges
  def feedback_badge(type, text = nil)
    color = feedback_color(type)
    content = text || type.to_s.titleize
    content_tag(:span, content, class: badge_class(color))
  end

  # Helper for conflict style badges
  def conflict_style_badge(style, text = nil)
    color = conflict_style_color(style)
    content = text || style
    content_tag(:span, content, class: badge_class(color))
  end

  def format_time_in_user_timezone(time, user = nil, format: nil)
    return '' if time.nil?
    
    user ||= current_person if respond_to?(:current_person)
    user = user.person if user.is_a?(CompanyTeammate)
    
    format ||= '%B %d, %Y at %I:%M %p %Z'
    timezone_name = user&.timezone.present? ? user.timezone : 'Eastern Time (US & Canada)'
    
    time.in_time_zone(timezone_name).strftime(format)
  end

  def format_date_in_user_timezone(time, user = nil, format: '%B %d, %Y')
    format_time_in_user_timezone(time, user, format: format)
  end

  # IANA timezone for JS Intl formatting (Consult OG / OGO wait banners).
  def current_person_iana_timezone
    user = current_person if respond_to?(:current_person)
    TimezoneService.iana_identifier(user&.timezone_or_default)
  end

  # Candidate review: when observer == observee, default observer to the logged-in viewer.
  def candidate_items_for_review(items)
    viewer = current_company_teammate if respond_to?(:current_company_teammate)
    OgCandidateReview::DefaultObserverToViewer.apply(items, viewer: viewer)
  end

  # Step 3: one row per Step 2 worthy cue, in transcript time order.
  def consult_step3_review_bundle(items, cues:)
    prepared = candidate_items_for_review(items).map { |item| consult_normalize_item_rateables(item) }
    cue_by_id = Array(cues).each_with_object({}) do |cue, memo|
      cue = cue.with_indifferent_access
      memo[cue[:id].to_s] = cue
    end
    cue_links = prepared.each_with_object({}) do |item, memo|
      cue_id = item[:cue_id].presence || item[:id]
      memo[item[:id].to_s] = [cue_id.to_s] if cue_by_id[cue_id.to_s]
    end
    # Fallback for legacy rows without cue_id.
    if cue_links.empty?
      cue_links = PossibleObservationConsults::MatchCuesToItems.call(cues: cues, items: prepared)
    end
    sorted = prepared.sort_by do |item|
      cue_id = (item[:cue_id].presence || item[:id]).to_s
      start_ms = cue_by_id[cue_id]&.[](:start_ms)&.to_i
      start_ms ||= Array(cue_links[item[:id].to_s]).filter_map { |id| cue_by_id[id]&.[](:start_ms)&.to_i }.min
      [start_ms || Float::INFINITY, item[:id].to_s]
    end
    { items: sorted, cue_links: cue_links, cue_by_id: cue_by_id }
  end

  # Form round-trips and some persisted rows store suggested_rateables as an indexed Hash
  # ({"0"=>..., "1"=>...}). Array(hash) becomes [["0", {...}], ...] and breaks the view.
  def consult_suggested_rateables(item)
    item = item.with_indifferent_access
    raw = item[:suggested_rateables]
    rows =
      case raw
      when Hash, ActiveSupport::HashWithIndifferentAccess
        raw.sort_by { |key, _| key.to_s.to_i }.map(&:last)
      when Array
        raw
      else
        []
      end
    rows = rows.filter_map do |row|
      next unless row.is_a?(Hash)

      row.with_indifferent_access
    end
    if rows.blank? && item[:suggested_rateable_type].present?
      rows = [
        {
          rateable_type: item[:suggested_rateable_type],
          rateable_id: item[:suggested_rateable_id],
          rateable_name: item[:suggested_rateable_name],
          suggested_rating: item[:suggested_rating],
          confidence: item[:confidence]
        }.with_indifferent_access
      ]
    end
    rows
  end

  def consult_normalize_item_rateables(item)
    item = item.respond_to?(:with_indifferent_access) ? item.with_indifferent_access.deep_dup : item.deep_dup
    item[:suggested_rateables] = consult_suggested_rateables(item)
    item
  end

  def consult_item_timestamp_label(item, cue_links_by_item:, cue_by_id:)
    item = item.with_indifferent_access
    cue_ids = Array(cue_links_by_item[item[:id].to_s])
    cue_ids = [item[:cue_id].presence || item[:id]].compact if cue_ids.empty?
    cues = cue_ids.filter_map { |id| cue_by_id[id.to_s]&.with_indifferent_access }
    return nil if cues.empty?

    first = cues.min_by { |cue| cue[:start_ms].to_i }
    last = cues.max_by { |cue| cue[:end_ms].presence&.to_i || cue[:start_ms].to_i }
    start_label = first[:start].presence
    end_label = last[:end].presence
    return start_label if end_label.blank? || end_label == start_label

    "#{start_label} – #{end_label}"
  end

  def consult_rateable_type_label(type)
    case type.to_s
    when "Aspiration" then "Value"
    when "Assignment" then "Assignment"
    when "Ability" then "Ability"
    else type.to_s
    end
  end

  # Step 2 cue badge: caption-block count + why this row exists (AI/marker split + first-pass reason).
  def consult_cue_debug_pill(cue, annotation = {})
    cue = cue.with_indifferent_access
    annotation = annotation.with_indifferent_access
    parts = []
    blocks = cue[:source_block_count].to_i
    if cue[:merged] || blocks > 1
      parts << "#{blocks} #{'caption block'.pluralize(blocks)}"
    end

    moments_count = annotation[:moments_count].presence&.to_i || cue[:moments_count].to_i
    moment_index = annotation[:moment_index].presence&.to_i || cue[:moment_index].to_i
    split_source = annotation[:split_source].presence ||
                   (moments_count > 1 ? "ai_moment" : nil) ||
                   (cue[:split_from_cue_id].present? ? "discourse_marker" : nil)

    if split_source == "ai_moment" && moments_count > 1 && moment_index.positive?
      parts << "AI split #{moment_index}/#{moments_count}"
    elsif split_source == "discourse_marker" || cue[:split_from_cue_id].present?
      parts << "marker split"
    end

    reason = annotation[:first_pass_reason].to_s.strip
    parts << reason if reason.present?
    return if parts.empty?

    {
      label: parts.join(" · "),
      title: consult_cue_debug_pill_title(blocks: blocks, split_source: split_source, moments_count: moments_count, moment_index: moment_index, reason: reason)
    }
  end

  def consult_cue_debug_pill_title(blocks:, split_source:, moments_count:, moment_index:, reason:)
    bits = []
    bits << "#{blocks} nearby caption #{'block'.pluralize(blocks)} merged from the same speaker." if blocks > 1
    case split_source
    when "ai_moment"
      bits << "First-pass AI split this turn into #{moments_count} moments; this is moment #{moment_index}."
    when "discourse_marker"
      bits << "Split by a deterministic discourse marker (e.g. First,/Second,/My next two) before the AI pass."
    end
    bits << "AI reason: #{reason}" if reason.present?
    bits.join(" ")
  end

  # Consecutive runs of OGO-worthy vs not, for Step 2 tables.
  def consult_cue_worthiness_groups(cues, annotations)
    annotations = annotations || {}
    groups = []
    Array(cues).each do |raw|
      cue = raw.with_indifferent_access
      annotation = (annotations[cue[:id].to_s] || {}).with_indifferent_access
      worthy =
        if annotation.key?(:ogo_worthy)
          ActiveModel::Type::Boolean.new.cast(annotation[:ogo_worthy])
        else
          annotation[:cue_status].to_s == "ogo_worthy"
        end
      if groups.empty? || groups.last[:worthy] != worthy
        groups << { worthy: worthy, cues: [cue] }
      else
        groups.last[:cues] << cue
      end
    end
    groups
  end

  def consult_cue_group_time_range(cues)
    starts = Array(cues).filter_map { |c| c.with_indifferent_access[:start].presence }
    ends = Array(cues).filter_map { |c|
      cue = c.with_indifferent_access
      cue[:end].presence || cue[:start].presence
    }
    [starts.first, ends.last]
  end

  def consult_cue_group_time_range_label(cues)
    time_start, time_end = consult_cue_group_time_range(cues)
    if time_start.present? && time_end.present? && time_start != time_end
      "From #{time_start} to #{time_end}"
    elsif time_start.present?
      "Around #{time_start}"
    else
      "In this stretch"
    end
  end

  def consult_cue_group_speaker_summary(cues)
    speakers = Array(cues).filter_map { |c| c.with_indifferent_access[:speaker_label].to_s.presence }.uniq
    return "no speakers labeled" if speakers.empty?
    return speakers.first if speakers.one?
    return "#{speakers.first} and #{speakers.second}" if speakers.size == 2

    "#{speakers.first}, #{speakers.second}, and #{speakers.size - 2} more"
  end

  def consult_unworthy_cue_group_summary(cues)
    count = Array(cues).size
    "#{consult_cue_group_time_range_label(cues)}, #{pluralize(count, 'non-OGO-worthy cue')} (#{consult_cue_group_speaker_summary(cues)}). Expand to review."
  end

  def consult_rateable_confidence_tooltip(rateable)
    rateable = rateable.with_indifferent_access
    pct = (rateable[:confidence].to_f * 100).round
    example_label = ObservationRating.display_label(rateable[:suggested_rating]).to_s.downcase
    article = example_label.match?(/\A[aeiou]/i) ? "an" : "a"
    type_label = consult_rateable_type_label(rateable[:rateable_type])
    name = rateable[:rateable_name].to_s.presence || "this #{type_label.downcase}"
    "OG is #{pct}% confident that this is #{article} #{example_label} example of the #{type_label} #{name}"
  end

  def consult_item_outcome_saver_name(item)
    item = item.with_indifferent_access
    tid = item[:outcome_by_company_teammate_id].presence ||
          item[:dismissed_by_company_teammate_id].presence ||
          @consult&.creator_company_teammate_id
    tm = @selectable_teammates&.find { |row| row.id == tid.to_i }
    tm ||= CompanyTeammate.includes(:person).find_by(id: tid) if tid.present?
    tm&.person&.casual_name.presence || tm&.person&.display_name.presence || "Someone"
  end


  # Human-readable timeframe for the observations card empty state (anchored to last check-in or milestone when present).
  # since_date: start of range (anchor date or long ago), has_finalized: true when an anchor event exists (check-in or milestone).
  def observations_timeframe_description(since_date, has_finalized)
    if has_finalized && since_date.present?
      "from #{format_date_in_user_timezone(since_date, format: '%B %d, %Y')} to now"
    else
      "all-time"
    end
  end

  # Caption for the observations section on single-item check-in pages.
  # Options: aspiration, assignment, and/or ability for "involving X".
  def observations_section_caption(teammate, since_date, has_finalized, aspiration: nil, assignment: nil, ability: nil)
    casual_name = teammate.person.casual_name
    start_date = if has_finalized && since_date.present?
      format_date_in_user_timezone(since_date, format: '%B %d, %Y')
    else
      earliest = teammate.employment_tenures.minimum(:started_at)
      earliest.present? ? format_date_in_user_timezone(earliest, format: '%B %d, %Y') : format_date_in_user_timezone(since_date, format: '%B %d, %Y')
    end
    end_date = format_date_in_user_timezone(Time.current, format: '%B %d, %Y')
    involving = [aspiration&.name, assignment&.title, ability&.name].compact.first
    parts = ["Showing all observations about #{casual_name}, between #{start_date} and #{end_date}"]
    parts << "involving #{involving}" if involving.present?
    parts.join(", ") + "."
  end

  # Formats eligibility requirement details for aspirational values into a sentence (no object/title prefix).
  # details: { minimum_months_at_or_above_rating_criteria:, minimum_percentage_meeting:, minimum_percentage_exceeding: }
  def format_aspirational_values_requirement(details)
    return nil if details.blank?

    months = details[:minimum_months_at_or_above_rating_criteria] || details['minimum_months_at_or_above_rating_criteria']
    pct_meeting = details[:minimum_percentage_meeting] || details['minimum_percentage_meeting'] || details['minimum_percentage_of_aspirational_values_meeting']
    pct_exceeding = details[:minimum_percentage_exceeding] || details['minimum_percentage_exceeding'] || details['minimum_percentage_of_aspirational_values_exceeding']
    return nil if months.blank? || (pct_meeting.blank? && pct_exceeding.blank?)

    build_meeting_exceeding_sentence(pct_meeting, pct_exceeding, months)
  end

  # Formats eligibility requirement details for assignments into a sentence (no object/title prefix).
  # assignment_label is unused in the sentence; kept for API compatibility. Caller adds title when needed (e.g. position show).
  def format_assignments_requirement(details, assignment_label: "required assignments")
    return nil if details.blank?

    months = details[:minimum_months_at_or_above_rating_criteria] || details['minimum_months_at_or_above_rating_criteria']
    pct_meeting = details[:minimum_percentage_meeting] || details['minimum_percentage_meeting'] || details['minimum_percentage_of_assignments_meeting']
    pct_exceeding = details[:minimum_percentage_exceeding] || details['minimum_percentage_exceeding'] || details['minimum_percentage_of_assignments_exceeding']
    return nil if months.blank? || (pct_meeting.blank? && pct_exceeding.blank?)

    build_meeting_exceeding_sentence(pct_meeting, pct_exceeding, months)
  end

  # Shared sentence when both meeting and exceeding use the same timeframe: "At least X% meeting and Y% exceeding expectations for Z months."
  def build_meeting_exceeding_sentence(pct_meeting, pct_exceeding, months)
    m = months.to_i
    if pct_meeting.present? && pct_exceeding.present?
      "At least #{pct_meeting.to_i}% meeting and #{pct_exceeding.to_i}% exceeding expectations for #{m} months."
    elsif pct_meeting.present?
      "At least #{pct_meeting.to_i}% meeting expectations for #{m} months."
    elsif pct_exceeding.present?
      "At least #{pct_exceeding.to_i}% exceeding expectations for #{m} months."
    else
      nil
    end
  end

  # Returns a full eligibility criterion sentence including position + person context.
  # check: { key:, label:, status:, details: }
  # Optional position/teammate personalize the "In order to be eligible for…" framing.
  def format_eligibility_check_sentence(check, position: nil, teammate: nil)
    return nil if check.blank? || check[:status] == :not_configured

    must_clause = eligibility_check_must_clause(check)
    return nil if must_clause.blank?

    position_name = position&.display_name.presence || "this position"
    person_name = eligibility_sentence_person_name(teammate)
    "In order to be eligible for #{position_name}, #{person_name} must #{must_clause}"
  end

  def eligibility_sentence_person_name(teammate)
    return "a teammate" if teammate.blank?

    teammate.person.casual_name.presence || teammate.person.display_name.presence || "a teammate"
  end

  # Lowercase clause after "must …" for one eligibility check (includes trailing period).
  def eligibility_check_must_clause(check)
    return nil if check.blank? || check[:status] == :not_configured

    details = check[:details] || {}
    label = check[:label] || check[:key].to_s.humanize

    case check[:key]
    when :milestone_requirements
      "earn the required Ability Milestone for each ability listed below."
    when :mileage_requirements
      mileage_must_clause(details)
    when :position_check_in_requirements
      months = details[:minimum_months_at_or_above_rating_criteria] || details['minimum_months_at_or_above_rating_criteria']
      rating = details[:minimum_rating] || details['minimum_rating']
      if months.present? && rating.present?
        rating_val = rating.to_i
        rating_label = EmploymentTenure::POSITION_RATINGS[rating_val] ? position_rating_display(rating_val) : "rating #{rating}"
        "have at least #{months} months at or above #{rating_label}."
      end
    when :required_assignment_check_in_requirements
      clause = format_assignments_requirement(details)
      clause.present? ? "meet #{clause.sub(/\AAt least /i, 'at least ').sub(/\.\z/, '')} on required assignments." : nil
    when :unique_to_you_assignment_check_in_requirements
      clause = format_assignments_requirement(details, assignment_label: "unique-to-you assignments")
      clause.present? ? "meet #{clause.sub(/\AAt least /i, 'at least ').sub(/\.\z/, '')} on unique-to-you assignments." : nil
    when :company_aspirational_values_check_in_requirements
      clause = format_aspirational_values_requirement(details)
      clause.present? ? "meet #{clause.sub(/\AAt least /i, 'at least ').sub(/\.\z/, '')} on company aspirational values." : nil
    else
      label.present? ? "satisfy #{label.downcase} (see details above)." : nil
    end
  end

  def mileage_must_clause(details)
    if details[:threshold_type] == 'percentage' || details['threshold_type'] == 'percentage'
      pct = details[:threshold_value] || details['threshold_value']
      base = details[:minimum_required_from_milestones] || details['minimum_required_from_milestones']
      if pct.present? && base.present?
        "earn at least #{pct}% more than required Ability Milestone mileage (#{base} points)."
      elsif pct.present?
        "earn at least #{pct}% more than required Ability Milestone mileage."
      end
    else
      pts = details[:minimum_mileage_points] || details['minimum_mileage_points'] || details[:threshold_value] || details['threshold_value']
      pts.present? ? "earn at least #{pts} Ability Milestone Miles." : nil
    end
  end

  # Short summary sentence for one section on defaults pages.
  def eligibility_requirement_section_summary(key, details)
    format_eligibility_check_sentence(
      { key: key.to_sym, status: :passed, details: details || {} }
    ) || "Configured."
  end

  # Display label for each eligibility check (used on position show page where there is no section title).
  def eligibility_check_label(key)
    case key.to_sym
    when :milestone_requirements then "Required Ability Milestones"
    when :mileage_requirements then "Ability Milestone mileage"
    when :position_check_in_requirements then "Position check-ins"
    when :required_assignment_check_in_requirements then "Required assignments"
    when :unique_to_you_assignment_check_in_requirements then "Unique-to-you assignments"
    when :company_aspirational_values_check_in_requirements then "Company aspirational values"
    else key.to_s.humanize
    end
  end

  # Builds requirement sentences from a position's stored eligibility config (for position show page).
  # Each sentence is prefixed with the check label so the list is self-explanatory without section titles.
  def eligibility_requirements_sentences_from_config(position)
    return [] unless position

    config = PositionEligibilityResolver.resolve(position).record.to_eligibility_service_hash
    return [] if config.blank?
    keys = %w[
      milestone_requirements mileage_requirements position_check_in_requirements
      required_assignment_check_in_requirements unique_to_you_assignment_check_in_requirements
      company_aspirational_values_check_in_requirements
    ]
    sentences = keys.filter_map do |key|
      details = config[key] || config[key.to_sym]
      details = details.to_h if details.respond_to?(:to_h)
      configured = details.present? && details.respond_to?(:values) && details.values.any?(&:present?)
      check = { key: key.to_sym, details: details || {}, status: configured ? :passed : :not_configured }
      sentence = format_eligibility_check_sentence(check, position: position)
      next unless sentence.present?
      "#{eligibility_check_label(key)}: #{sentence}"
    end
    # Add milestone sentence if position has ability requirements but no explicit milestone config
    if sentences.none? { |s| s.include?("Required Ability Milestones") } && ability_milestone_requirements_for_position(position).any?
      milestone_sentence = format_eligibility_check_sentence(
        { key: :milestone_requirements, status: :passed, details: {} },
        position: position
      )
      sentences << "Required Ability Milestones: #{milestone_sentence}" if milestone_sentence.present?
    end
    sentences
  end

  # Reusable sentence for the business need criterion. Used in eligibility requirements page header.
  def eligibility_criterion_business_need_sentence(position: nil, teammate: nil)
    position_name = position&.display_name.presence || "this position"
    person_name = eligibility_sentence_person_name(teammate)
    "In order to be eligible for #{position_name}, #{person_name} must have an open seat for this position, or already sit in a seat associated with this position."
  end

  # Reusable intro sentence for the ability milestones requirement (no object prefix; caller adds title on position show).
  def eligibility_ability_milestones_intro_sentence
    "Meet the required Ability Milestone for each ability listed below."
  end

  # Popover HTML for an eligibility requirements section help icon.
  def eligibility_section_help_content(section_key)
    measures, how_to_read = eligibility_section_help_copy(section_key)
    return "" if measures.blank?

    parts = []
    parts << "<p class=\"mb-2\"><strong>What it measures</strong><br>#{ERB::Util.html_escape(measures)}</p>"
    parts << "<p class=\"mb-0\"><strong>How to read</strong><br>#{ERB::Util.html_escape(how_to_read)}</p>" if how_to_read.present?
    parts.join
  end

  def eligibility_section_help_copy(section_key)
    case section_key.to_sym
    when :non_ourgruuv
      [
        "Human judgment and context that OurGruuv cannot fully encode — conversations, team needs, and other subjective factors around seat changes.",
        "Expand for the explanation and the managerial hierarchy links who should stay aligned on eligibility."
      ]
    when :business_need
      [
        "Whether the organization currently needs someone in this position: an open seat exists, or the teammate already holds a seat for this title.",
        "Expand for seat details. The footer shows Eligible when a seat is open or already held; otherwise No Current Business Need."
      ]
    when :aspirational_values
      [
        "Whether the teammate’s company aspirational-values check-ins meet the position’s meeting/exceeding thresholds over the required months.",
        "Each row is one value. Colored blocks are the last 12 months (green = exceeding, blue = meeting, orange = working to meet, grey = none). The right column and footer summarize eligibility for this criterion."
      ]
    when :required_assignments
      [
        "Whether check-ins on the position’s required assignments meet the meeting/exceeding thresholds over the required months.",
        "Each row is one required assignment. Month blocks and the Position Requirement column show status; the footer totals whether this criterion is met."
      ]
    when :unique_to_you
      [
        "Whether unique-to-you (non-required) assignments meet this position’s expectations — or, when not required, the teammate’s active unique-to-you work as a growth signal.",
        "When shown as a requirement, read it like required assignments. When shown only because the teammate already has unique-to-you work, the note explains it’s growth-oriented rather than a hard gate for this position."
      ]
    when :milestones
      [
        "Whether the teammate has earned the required Ability Milestone level for each ability this position (and its required assignments) expect.",
        "Each row is an ability. Filled circles are earned levels; Pass / Working to meet shows whether that ability’s requirement is met. The footer summarizes overall Ability Milestone eligibility."
      ]
    when :mileage
      [
        "Whether the teammate’s total Ability Milestone Miles meet the position’s mileage threshold (absolute points, or a percentage more than the miles from required Ability Milestones).",
        "Expand for the earned vs required mileage equation. The footer compares total miles earned to the minimum required for this criterion."
      ]
    when :position_ratings
      [
        "Whether overall position check-in ratings meet the minimum rating for enough months in the lookback window.",
        "The single row shows month-by-month position ratings. The footer summarizes whether this criterion is met."
      ]
    else
      [nil, nil]
    end
  end

  # Reusable sentence for one ability milestone requirement. Uses "Ability Milestone" and the alternative wording (e.g. Advanced, Expert).
  # Example: "Communication: Ability Milestone 2 (Advanced)"
  def eligibility_ability_milestone_requirement_sentence(ability, minimum_milestone_level)
    return nil if ability.blank? || minimum_milestone_level.blank?
    word = milestone_level_display(minimum_milestone_level.to_i)
    "#{ability.name}: Ability Milestone #{minimum_milestone_level} (#{word})"
  end

  # Array of { ability:, minimum_milestone_level: } from position direct + required assignments (max per ability).
  # Uses MyGrowthAbilityMilestoneRows (same union as My Growth > Abilities).
  def ability_milestone_requirements_for_position(position)
    structured = MyGrowthAbilityMilestoneRows.structured_requirements_by_ability_id(position)
    return [] if structured.blank?

    abilities = Ability.where(id: structured.keys).index_by(&:id)
    structured.keys.filter_map do |ability_id|
      ability = abilities[ability_id]
      next unless ability

      {
        ability: ability,
        minimum_milestone_level: structured[ability_id][:minimum_milestone_level]
      }
    end.sort_by { |h| h[:ability].name }
  end

  # Combined milestone requirements for position show page:
  # one row per ability with the required max milestone plus all requirement sources.
  # Returns rows: { ability:, minimum_milestone_level:, sources: [ "Direct (M2)", "Assignment Name (M3)" ] }
  # Uses MyGrowthAbilityMilestoneRows (same union as My Growth > Abilities).
  def all_milestone_requirement_rows_for_position(position)
    structured = MyGrowthAbilityMilestoneRows.structured_requirements_by_ability_id(position)
    return [] if structured.blank?

    abilities = Ability.where(id: structured.keys).index_by(&:id)
    structured.keys.filter_map do |ability_id|
      ability = abilities[ability_id]
      next unless ability

      source_labels = structured[ability_id][:sources].map do |src|
        case src[:kind]
        when :direct
          "Direct (M#{src[:level].to_i})"
        when :assignment
          assignment = src[:assignment]
          label = assignment&.title.presence || "Assignment ##{assignment&.id}"
          "#{label} (M#{src[:level].to_i})"
        end
      end
      {
        ability: ability,
        minimum_milestone_level: structured[ability_id][:minimum_milestone_level],
        sources: source_labels
      }
    end.sort_by { |row| row[:ability].name }
  end

  # Popover body for ability milestone radios: optional "required by" line + milestone markdown.
  def ability_milestone_level_popover_html(ability, level, required_by_titles: [])
    parts = []
    titles = Array(required_by_titles).map(&:presence).compact
    if titles.any?
      parts << tag.div(class: "small fw-semibold text-start mb-2") do
        "Milestone #{level} is required by #{titles.to_sentence}."
      end
    end
    parts << complete_picture_unearned_milestone_popover_html(ability, level)
    tag.div(class: "text-start") { safe_join(parts) }
  end

  # Returns :pass, :maybe, or :miss for one aspirational value row given monthly statuses and requirement.
  # monthly_statuses: [ { status: :exceeding|:meeting|:working_to_meet|:none }, ... ]
  # Pass: at least minimum_months with rating at or above minimum_rating.
  # Miss: at least one month with rating below minimum_rating.
  # Maybe: no month below, but not enough qualifying months yet.
  def aspirational_value_row_result(monthly_statuses, minimum_rating, minimum_months)
    return nil if monthly_statuses.blank?
    rating = minimum_rating.to_s.presence
    months_required = minimum_months.to_i
    return nil if rating.blank? || months_required <= 0

    rating_order = { 'exceeding' => 3, 'meeting' => 2, 'working_to_meet' => 1 }
    min_level = rating_order[rating] || 0

    qualifying = monthly_statuses.count { |c| c[:status] != :none && (rating_order[c[:status].to_s] || 0) >= min_level }
    below = monthly_statuses.count { |c| c[:status] != :none && (rating_order[c[:status].to_s] || 0) < min_level }

    return :miss if below >= 1
    return :pass if qualifying >= months_required
    :maybe
  end

  # Returns :pass, :maybe, or :miss using two bars (meeting and/or exceeding) from details.
  # details: { minimum_months_at_or_above_rating_criteria:, minimum_percentage_meeting:, minimum_percentage_exceeding: }
  # When both meeting and exceeding are required, row must pass both bars.
  def aspirational_value_row_result_for_details(monthly_statuses, details)
    return nil if monthly_statuses.blank? || details.blank?

    months = (details[:minimum_months_at_or_above_rating_criteria] || details['minimum_months_at_or_above_rating_criteria']).to_i
    return nil if months <= 0

    meeting_required = (details[:minimum_percentage_meeting] || details['minimum_percentage_meeting']).present?
    exceeding_required = (details[:minimum_percentage_exceeding] || details['minimum_percentage_exceeding']).present?

    if meeting_required && exceeding_required
      aspirational_value_row_result_dual(monthly_statuses, months, meeting_required: true, exceeding_required: true)
    elsif exceeding_required
      aspirational_value_row_result(monthly_statuses, 'exceeding', months)
    elsif meeting_required
      aspirational_value_row_result(monthly_statuses, 'meeting', months)
    else
      nil
    end
  end

  # Dual bar: row passes when (meeting bar not required or row passes meeting) and (exceeding bar not required or row passes exceeding).
  def aspirational_value_row_result_dual(monthly_statuses, minimum_months, meeting_required:, exceeding_required:)
    return nil if monthly_statuses.blank? || minimum_months <= 0

    result_meeting = meeting_required ? aspirational_value_row_result(monthly_statuses, 'meeting', minimum_months) : :pass
    result_exceeding = exceeding_required ? aspirational_value_row_result(monthly_statuses, 'exceeding', minimum_months) : :pass

    return :miss if result_meeting == :miss || result_exceeding == :miss
    return :pass if result_meeting == :pass && result_exceeding == :pass
    :maybe
  end

  # True when exceeding is required and the row has at least one month rated "working_to_meet" (disqualifier).
  def row_has_disqualifier?(monthly_statuses, details_or_minimum_rating)
    return false if monthly_statuses.blank?

    exceeding_required = if details_or_minimum_rating.is_a?(Hash)
      (details_or_minimum_rating[:minimum_percentage_exceeding] || details_or_minimum_rating['minimum_percentage_exceeding']).present?
    else
      details_or_minimum_rating.to_s == 'exceeding'
    end
    return false unless exceeding_required

    monthly_statuses.any? { |c| c[:status] == :working_to_meet }
  end

  def available_timezones
    ActiveSupport::TimeZone.all.map { |tz| [tz.name, tz.name] }
  end
  
  def potential_employee_reason(person)
    reasons = []
    if person.teammates.exists?
      reasons << "Has access permissions"
    end
    if person.huddle_participants.exists?
      reasons << "Participated in huddles"
    end
    reasons.join(", ")
  end

  # Notification debug helper methods
  def notification_type_badge_class(notification_type)
    case notification_type
    when 'huddle_announcement'
      'bg-primary'
    when 'huddle_summary'
      'bg-info'
    when 'huddle_feedback'
      'bg-success'
    when 'test'
      'bg-warning'
    else
      'bg-secondary'
    end
  end

  def status_badge_class(status)
    case status
    when 'preparing_to_send'
      'bg-warning'
    when 'sent_successfully'
      'bg-success'
    when 'send_failed'
      'bg-danger'
    else
      'bg-secondary'
    end
  end

  # Make policy available in views
  def policy(record)
    # Try to get pundit_user from controller context
    pundit_user_struct = if respond_to?(:pundit_user)
      pundit_user
    elsif defined?(@controller) && @controller.respond_to?(:pundit_user)
      @controller.pundit_user
    elsif respond_to?(:current_company_teammate) && current_company_teammate
      # Fallback: create pundit_user structure from current_company_teammate
      OpenStruct.new(user: current_company_teammate, impersonating_teammate: nil)
    else
      Raven.capture_message("ApplicationHelper: pundit_user_struct is nil, so returning current_person which will likely cause failures", level: :warning)
      # Last resort: try current_person (may not work correctly)
      current_person if respond_to?(:current_person)
    end
    Pundit.policy(pundit_user_struct, record)
  end

  # Markdown rendering helper (Redcarpet with GFM-style tables).
  # Tables require a separator row after the header, e.g.:
  #   | Col A | Col B |
  #   | --- | --- |
  #   | cell | cell |
  def render_markdown(text)
    return '' if text.blank?
    
    # Trim whitespace to avoid extra newlines
    text = text.strip
    
    markdown = Redcarpet::Markdown.new(
      Redcarpet::Render::HTML,
      autolink: true,
      tables: true,
      fenced_code_blocks: true,
      strikethrough: true,
      superscript: true,
      underline: true,
      highlight: true,
      # quote: disabled — wraps "..." in <q> before inline markdown runs, so bold/italic/links
      # inside quoted outcome text (common for sentiment outcomes) render as literal characters.
      footnotes: true
    )
    
    # Render markdown and then convert remaining newlines to <br/> tags.
    # First collapse newlines so list structure doesn't get extra <br/>:
    # - Between HTML tags (e.g. </li>\n<li>) so sibling items don't get gaps.
    # - Before an opening tag (e.g. "Parent item\n<ul>") so nested lists don't get a gap.
    rendered = markdown.render(text)
    rendered = rendered.gsub(/>\s*\n\s*</m, '><')
    rendered = rendered.gsub(/\n\s*</m, '<')
    rendered.gsub(/\n/, '<br/>').gsub(/<br\/>$/, '').html_safe
  end

  # Plain text for pasting into external AI prompts (strip markdown noise, keep readable lines).
  def markdown_to_plain_text(text)
    return '' if text.blank?

    html = Redcarpet::Markdown.new(
      Redcarpet::Render::HTML,
      autolink: true,
      tables: true,
      fenced_code_blocks: true,
      strikethrough: true
    ).render(text.to_s.strip)

    plain = strip_tags(html)
    CGI.unescapeHTML(plain.to_s).gsub(/[ \t]+\n/, "\n").gsub(/\n{3,}/, "\n\n").strip
  end

  # Observation sort options helper
  def observation_sort_options
    [
      ['Most Recent', 'observed_at_desc'],
      ['Oldest First', 'observed_at_asc'],
      ['Most Ratings', 'ratings_count_desc'],
      ['Alphabetical', 'story_asc']
    ]
  end

  def privacy_level_class(privacy_level)
    case privacy_level
    when 'observer_only'
      'text-muted'
    when 'observed_only'
      'text-info'
    when 'managers_only'
      'text-warning'
    when 'observed_and_managers'
      'text-primary'
    when 'public_observation'
      'text-success'
    else
      'text-muted'
    end
  end

  # --- Start page preference (where to land when logging in or clicking org's Gruuv in header) ---
  DEFAULT_START_PAGE = 'og_academy'
  # Insights chart only: unset preference (distinct from explicitly choosing DEFAULT_START_PAGE)
  START_PAGE_NEVER_SET = 'never_set'
  START_PAGE_VALUES = %w[
    og_academy start_here about_me one_on_one_hub clarity_check_in_hub get_shit_done protect_flow
    goals company_goals my_growth_experiences my_growth_abilities my_growth_goals
    observations_involving_me my_teams kudos celebrate_milestones insights
  ].freeze
  START_PAGE_CHART_LABELS = {
    'never_set' => 'Never set (OG Academy)',
    'og_academy' => 'OG Academy',
    'start_here' => 'Start Here page',
    'about_me' => 'About Me',
    'one_on_one_hub' => "One Clarity Action",
    'clarity_check_in_hub' => 'Clarity Check-In Hub',
    'get_shit_done' => 'Get Shit Done',
    'protect_flow' => 'OG Health',
    'goals' => 'Goals',
    'company_goals' => 'Organization Goals',
    'my_growth_experiences' => 'My Growth · Experiences',
    'my_growth_abilities' => 'My Growth · Abilities',
    'my_growth_goals' => 'My Growth · Goals',
    'observations_involving_me' => 'Observations involving me',
    'my_teams' => 'My teams',
    'kudos' => 'Kudos',
    'celebrate_milestones' => 'Celebrate Milestones',
    'insights' => 'Insights'
  }.freeze

  def start_page_preference_key(organization)
    "start_page_#{organization.id}"
  end

  def start_page_preference(organization, person)
    return DEFAULT_START_PAGE unless person
    pref = UserPreference.for_person(person).preference(start_page_preference_key(organization))
    pref.presence || DEFAULT_START_PAGE
  end

  def preferred_start_page_path(organization, company_teammate)
    return dashboard_organization_path(organization) unless company_teammate
    value = start_page_preference(organization, company_teammate.person)
    start_page_value_to_path(value, organization, company_teammate)
  end

  def start_page_value_to_path(value, organization, company_teammate)
    case value.to_s
    when 'og_academy'
      organization_og_academy_path(organization)
    when 'start_here'
      organization_start_here_path(organization)
    when 'about_me'
      about_me_organization_company_teammate_path(organization, company_teammate)
    when 'one_on_one_hub'
      organization_company_teammate_one_on_one_link_path(organization, company_teammate)
    when 'clarity_check_in_hub'
      hub_organization_company_teammate_check_ins_path(organization, company_teammate)
    when 'get_shit_done'
      organization_get_shit_done_path(organization)
    when 'protect_flow'
      organization_og_health_path(organization)
    when 'goals'
      organization_goals_path(organization, owner_id: "CompanyTeammate_#{company_teammate.id}")
    when 'company_goals'
      organization_goals_path(organization, owner_id: 'everyone_in_company')
    when 'my_growth_experiences'
      my_growth_experiences_organization_company_teammate_path(organization, company_teammate)
    when 'my_growth_abilities'
      my_growth_abilities_organization_company_teammate_path(organization, company_teammate)
    when 'my_growth_goals'
      my_growth_goals_organization_company_teammate_path(organization, company_teammate)
    when 'observations_involving_me'
      organization_observations_path(organization, involving_teammate_id: company_teammate.id)
    when 'my_teams'
      organization_teams_path(organization, member_of: 'me')
    when 'kudos'
      organization_observations_path(organization, privacy: %w[public_to_company public_to_world], spotlight: 'most_observed', view: 'wall')
    when 'celebrate_milestones'
      celebrate_milestones_organization_path(organization)
    when 'insights'
      organization_insights_path(organization)
    else
      organization_og_academy_path(organization)
    end
  end

  def start_page_chart_label(value)
    START_PAGE_CHART_LABELS[value.to_s] || value.to_s.humanize
  end

  def start_page_options_for_select(organization, company_teammate)
    return [] unless organization && company_teammate
    casual = company_teammate.person.casual_name.presence || 'Me'
    gsd_label = company_label_for('get_shit_done', 'Get Shit Done')
    org_name = organization.name.presence || 'Organization'
    [
      ['OG Academy', 'og_academy'],
      ['Start Here page', 'start_here'],
      ["About #{casual}", 'about_me'],
      ["#{casual}'s One Clarity Action", 'one_on_one_hub'],
      ["#{casual}'s Clarity Check-In Hub", 'clarity_check_in_hub'],
      ["#{casual}'s #{gsd_label} list", 'get_shit_done'],
      ['OG Health', 'protect_flow'],
      ["#{casual}'s Goals", 'goals'],
      ["#{org_name} Goals", 'company_goals'],
      ['My Growth · Experiences', 'my_growth_experiences'],
      ['My Growth · Abilities', 'my_growth_abilities'],
      ['My Growth · Goals', 'my_growth_goals'],
      ["Observations involving #{casual}", 'observations_involving_me'],
      ["#{casual}'s teams", 'my_teams'],
      ["#{org_name} Kudos", 'kudos'],
      ['Celebrate Milestones', 'celebrate_milestones'],
      ['Insights', 'insights']
    ].compact
  end

  def start_page_label_for_value(organization, company_teammate, value)
    return "Unknown" if value.blank?

    options = start_page_options_for_select(organization, company_teammate)
    options_hash = options.to_h
    options_hash[value.to_s] || value.to_s.humanize
  end

  def start_page_dashboard_summary_for_person(organization, company_teammate, person)
    widgets = start_page_dashboard_widget_ids_for_person(person)
    return { title: "No Start Here configuration", tooltip: nil, preset_name: nil, has_configuration: false } if widgets.empty?

    preset_name = start_page_dashboard_preset_name_for_widget_ids(widgets)
    if preset_name.present?
      return {
        title: preset_name,
        tooltip: start_page_dashboard_widget_labels(widgets, organization, company_teammate).join(", "),
        preset_name: preset_name,
        has_configuration: true
      }
    end

    labels = start_page_dashboard_widget_labels(widgets, organization, company_teammate)
    preview = labels.first(3).join(", ")
    {
      title: "#{widgets.count} widgets: #{preview}",
      tooltip: labels.join(", "),
      preset_name: nil,
      has_configuration: true
    }
  end

  def start_page_dashboard_widget_ids_for_person(person)
    pref = UserPreference.for_person(person).preferences[StartHereDashboardService::PREFERENCE_KEY]
    return [] unless pref.is_a?(Hash)

    pref.stringify_keys
      .select { |_id, slot| slot.is_a?(Hash) && slot["position"].present? }
      .sort_by { |_id, slot| slot["position"].to_i }
      .map(&:first)
  end

  def start_page_dashboard_preset_name_for_widget_ids(widget_ids)
    return nil if widget_ids.blank?

    presets = {
      manager: "Manager default",
      non_manager: "Non-manager default",
      og_enthusiast: "OG enthusiast default"
    }

    presets.each do |key, label|
      return label if StartHere::Widget::Presets.widget_ids_for(key) == widget_ids
    end

    nil
  end

  def start_page_dashboard_widget_labels(widget_ids, organization, company_teammate)
    context = StartHere::Widget::Context.new(
      view: self,
      organization: organization,
      company_teammate: company_teammate,
      person: company_teammate&.person
    )

    widget_ids.filter_map do |wid|
      StartHere::Widget::Registry.instance(wid, context).display_title
    rescue StandardError
      nil
    end
  end

  # Authenticated header brand links to the user's preferred start page.
  def organization_header_brand_path(organization, company_teammate)
    return dashboard_organization_path(organization) unless company_teammate

    preferred_start_page_path(organization, company_teammate)
  end

  def start_here_dashboard_service
    StartHereDashboardService.new(
      view: self,
      organization: current_organization,
      company_teammate: current_company_teammate,
      person: current_person
    )
  end

  # Standalone Start Here page sunset (redirect to OG Academy thereafter).
  START_HERE_RETIREMENT_DATE = Date.new(2026, 12, 1)

  def start_here_retirement_date
    START_HERE_RETIREMENT_DATE
  end

  def start_here_retirement_date_label
    date = start_here_retirement_date
    date.strftime("%B #{date.day}, %Y")
  end

  # Returns "a" or "an" based on whether the word starts with a vowel sound
  def indefinite_article(word)
    return 'a' if word.blank?
    
    # Get the first letter (case-insensitive)
    first_char = word.to_s.strip[0]&.downcase
    
    # Words that start with vowel sounds use "an"
    # This handles most common cases, though not perfect (e.g., "hour", "honor")
    if %w[a e i o u].include?(first_char)
      'an'
    else
      'a'
    end
  end
end
