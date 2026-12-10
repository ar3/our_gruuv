# frozen_string_literal: true

module Organizations
  class PossibleObservationConsultsController < OrganizationNamespaceBaseController
    before_action :authenticate_person!
    before_action :set_consult, only: %i[
      show update confirm_teammates extract re_extract
      extraction_status first_pass_status create_draft_observations
      save_labels download_prompt_debug update_speaker_map rebuild_speaker_map
    ]
    after_action :verify_authorized

    def index
      authorize PossibleObservationConsult
      scoped = policy_scope(PossibleObservationConsult)
      @prompt_debug_count = scoped.prompt_debug.count
      @type_filter = params[:type].to_s.presence_in(%w[transcript slack])
      consults = scoped.recent_first.limit(50).to_a
      slack_searches = load_hub_slack_searches.to_a
      @slack_searches_polling = slack_searches.any?(&:hub_in_flight?)

      rows = []
      consults.each { |consult| rows << { type: :transcript, record: consult, created_at: consult.created_at } }
      slack_searches.each { |search| rows << { type: :slack, record: search, created_at: search.created_at } }
      rows.select! { |row| row[:type].to_s == @type_filter } if @type_filter
      @hub_rows = rows.sort_by { |row| -row[:created_at].to_f }
    end

    def slack_search_statuses
      authorize PossibleObservationConsult, :index?
      searches = load_hub_slack_searches
      render json: {
        searches: searches.map { |search| hub_slack_search_payload(search) },
        polling: searches.any?(&:hub_in_flight?)
      }
    end

    def new
      authorize PossibleObservationConsult
      debug = prompt_debug_param?
      @consult = PossibleObservationConsult.new(
        organization: organization,
        creator_company_teammate: current_company_teammate,
        prompt_debug: debug,
        display_name: default_consult_display_name(debug: debug)
      )
    end

    def create
      authorize PossibleObservationConsult
      debug = prompt_debug_param?
      @consult = PossibleObservationConsult.new(consult_params.merge(
                                                  organization: organization,
                                                  creator_company_teammate: current_company_teammate,
                                                  people_status: "suggested",
                                                  extraction_status: "ready",
                                                  first_pass_status: "pending",
                                                  prompt_debug: debug
                                                ))
      attach_source!(@consult)

      if @consult.save
        after_source_saved!(@consult)
      else
        render :new, status: :unprocessable_entity
      end
    end

    def import_google_meet
      authorize PossibleObservationConsult, :import_google_meet?
      redirect_to new_organization_possible_observation_consult_path(organization),
                  alert: "Google Meet import is coming soon. Upload or paste a Meet transcript instead."
    end

    def import_zoom
      authorize PossibleObservationConsult, :import_zoom?
      redirect_to new_organization_possible_observation_consult_path(organization),
                  alert: "Zoom import is coming soon. Upload or paste a Zoom transcript instead."
    end

    def show
      authorize @consult
      load_show_context
    end

    def confirm_teammates
      authorize @consult
      if params[:speaker_map].present? || params[:cue_annotations].present?
        PossibleObservationConsults::PersistPeopleMapService.call(
          consult: @consult,
          speaker_map_params: params[:speaker_map],
          cue_annotations_params: params[:cue_annotations]
        )
        @consult.reload
        Transcripts::LearnTeammateNameAliases.call(
          consult: @consult,
          created_by: current_company_teammate
        )
        ids = PossibleObservationConsults::DeriveConfirmedTeammateIds.call(consult: @consult)
      else
        ids = Array(params[:confirmed_teammate_ids]).map(&:to_i).reject(&:zero?).uniq
      end

      org_ids = organization.self_and_descendants.map(&:id)
      valid_ids = CompanyTeammate.where(id: ids, organization_id: org_ids).pluck(:id)

      if valid_ids.empty?
        redirect_to organization_possible_observation_consult_path(organization, @consult),
                    alert: "Resolve at least one observer or observee to a teammate before running OG Consult."
        return
      end

      @consult.update!(
        confirmed_teammate_ids: valid_ids,
        people_status: "confirmed",
        extraction_status: "pending",
        extraction_error: nil,
        extractions: {}
      )
      PossibleObservationConsultExtractionJob.perform_later(
        @consult.id,
        model_id: Llm::TranscriptCueRatingsExtractor.model_id
      )
      redirect_to consult_path,
                  notice: "Step 3 started — drafting OGOs for the confirmed people."
    end

    def extract
      authorize @consult
      @consult.update!(extraction_status: "pending", extraction_error: nil, extractions: {})
      PossibleObservationConsultExtractionJob.perform_later(
        @consult.id,
        model_id: Llm::TranscriptCueRatingsExtractor.model_id
      )
      redirect_to consult_path, notice: "OG Consult started again."
    end

    def re_extract
      extract
    end

    # Save all: actualize every row's status — dismiss dismissed rows, promote included
    # rows to draft OGOs, and leave "reviewing" rows as unprocessed candidates. When
    # dismiss_item_id / promote_item_id is present, act on that single row instead.
    def update
      authorize @consult
      items = normalize_items_param(params[:items])
      if params[:dismiss_item_id].present?
        dismiss_single!(items, params[:dismiss_item_id].to_s)
      elsif params[:promote_item_id].present?
        promote_single!(items, params[:promote_item_id].to_s, publish: false)
      elsif params[:publish_item_id].present?
        promote_single!(items, params[:publish_item_id].to_s, publish: true)
      else
        save_all!(items)
      end
      Llm::InvocationOutcome.sync_consult_review(@consult.reload)
    end

    # Backward-compatible route; behaves like Save all.
    def create_draft_observations
      authorize @consult
      items = normalize_items_param(params[:items])
      save_all!(items)
      Llm::InvocationOutcome.sync_consult_review(@consult.reload)
    end

    # Prompt-debug hone loop: persist Include/Dismiss/edits without creating draft OGOs.
    def save_labels
      authorize @consult
      items = normalize_items_param(params[:items])
      if items.empty?
        redirect_to consult_path, alert: "No candidate rows to save."
        return
      end

      @consult.replace_extraction_items!(items)
      dismissed_count = items.count { |item| item["dismissed_at"].present? }
      included_count = items.count { |item| included_item?(item) }
      notice = "Labels saved (no drafts created)."
      notice += " #{included_count} would include." if included_count.positive?
      notice += " #{dismissed_summary(dismissed_count)}" if dismissed_count.positive?
      Llm::InvocationOutcome.sync_consult_review(@consult.reload)
      redirect_to consult_path, notice: notice
    end

    def download_prompt_debug
      authorize @consult
      consultation = OgConsultation.latest_for(
        subject: @consult,
        kind: OgConsultation::KIND_OGO_SEARCH_CONSULT
      )
      payload = PossibleObservationConsults::PromptDebugPayload.call(
        consult: @consult,
        consultation: consultation
      )
      filename = "ogo-consult-#{@consult.id}-prompt-debug-#{Time.current.strftime('%Y%m%d-%H%M%S')}.json"
      send_data JSON.pretty_generate(payload),
                filename: filename,
                type: "application/json",
                disposition: "attachment"
    end

    def update_speaker_map
      authorize @consult
      PossibleObservationConsults::PersistPeopleMapService.call(
        consult: @consult,
        speaker_map_params: params[:speaker_map],
        cue_annotations_params: params[:cue_annotations]
      )

      if @consult.reload.extraction_status == "completed" && @consult.extraction_items.any?
        remapped = PossibleObservationConsults::ApplySpeakerMapToItems.call(
          items: @consult.extraction_items,
          speaker_map: @consult.speaker_map,
          cue_annotations: @consult.cue_annotations,
          cues: @consult.moment_cues
        )
        @consult.replace_extraction_items!(remapped)
      end

      redirect_to consult_path, notice: "People map saved."
    end

    def rebuild_speaker_map
      authorize @consult, :update_speaker_map?
      @consult.update!(first_pass_status: "pending", first_pass_error: nil, people_status: "suggested",
                       confirmed_teammate_ids: [], extraction_status: "ready", extractions: {})
      PossibleObservationConsultFirstPassJob.perform_later(@consult.id)
      redirect_to consult_path, notice: "Re-running first pass to see who is observing whom…"
    end

    def extraction_status
      authorize @consult
      consultation = OgConsultation.latest_for(
        subject: @consult,
        kind: OgConsultation::KIND_OGO_SEARCH_CONSULT
      )
      progress_extras = {
        search_error: @consult.extraction_error,
        processed_teammates_count: @consult.processed_teammate_ids.size,
        confirmed_teammates_count: Array(@consult.confirmed_teammate_ids).size,
        items_count: @consult.extraction_items.size
      }
      payload =
        if consultation
          OgConsultations::StatusPayload.for_consultation(
            consultation,
            status: @consult.extraction_status,
            **progress_extras
          )
        else
          OgConsultations::StatusPayload.for_heartbeat(
            record: @consult,
            status: @consult.extraction_status,
            **progress_extras
          )
        end
      render json: payload
    end

    def first_pass_status
      authorize @consult
      render json: OgConsultations::StatusPayload.for_heartbeat(
        record: @consult,
        status: @consult.first_pass_status,
        error: @consult.first_pass_error
      )
    end

    private

    def set_consult
      @consult = policy_scope(PossibleObservationConsult).find(params[:id])
    end

    def consult_params
      params.require(:possible_observation_consult).permit(:display_name, :source_text, :source_file)
    end

    # Opt-in hone loop: /possible_observation_consults/new?debug=true (also accepts form hidden field).
    def prompt_debug_param?
      cast = ActiveModel::Type::Boolean.new
      return true if cast.cast(params[:debug])
      return true if cast.cast(params.dig(:possible_observation_consult, :prompt_debug))

      false
    end

    def default_consult_display_name(debug:)
      stamp = Time.current.strftime("%Y-%m-%d %H:%M")
      debug ? "OG Consult debug #{stamp}" : "OG Consult #{stamp}"
    end

    def attach_source!(consult)
      file = params.dig(:possible_observation_consult, :source_file)
      consult.source_file.attach(file) if file.present?
    end

    def after_source_saved!(consult, notice: "Transcript saved. Doing the first pass to see who is observing whom…")
      suggested = PossibleObservationConsults::SuggestTeammatesFromText.call(
        organization: organization,
        plaintext: consult.plaintext
      )
      consult.update!(suggested_teammate_ids: suggested.map(&:id), first_pass_status: "pending", first_pass_error: nil)
      PossibleObservationConsultFirstPassJob.perform_later(consult.id)
      redirect_to organization_possible_observation_consult_path(organization, consult), notice: notice
    end

    def load_hub_slack_searches
      return PossibleObservationSlackSearch.none unless current_company_teammate

      policy_scope(PossibleObservationSlackSearch)
        .where(creator_company_teammate_id: current_company_teammate.id)
        .recent_first
        .limit(50)
        .includes(:subject_company_teammate, :message_batches, subject_company_teammate: :person)
    end

    def hub_slack_search_payload(search)
      batches = search.message_batches.to_a
      stats = PossibleObservationSlackSearches::RunStats.call(search: search)
      {
        id: search.id,
        phase: search.hub_phase,
        search_status: search.search_status,
        batches_total: batches.size,
        batches_completed: batches.count { |b| b.extraction_status == "completed" },
        pogo_count: stats.pogos_reviewing + stats.pogos_dismissed + stats.pogos_published,
        dismissed_pogo_count: stats.pogos_dismissed,
        promoted_pogo_count: stats.pogos_published,
        reviewing_pogo_count: stats.pogos_reviewing,
        memo_hit_count: stats.messages_already_memoized
      }
    end

    def consult_path
      organization_possible_observation_consult_path(organization, @consult)
    end

    def included_item?(item)
      ActiveModel::Type::Boolean.new.cast(item["include"])
    end

    # One-at-a-time promote (Create draft OGO now / Create published OGO now). Saves the
    # current on-screen state, promotes just the targeted row to a draft OGO, then (when
    # publishing) publishes it only if the viewer is the resolved observer.
    def promote_single!(items, target_id, publish:)
      target = items.find { |item| item["id"].to_s == target_id }
      if target.nil?
        redirect_to consult_path, alert: "Candidate not found."
        return
      end
      if target["observation_id"].present?
        redirect_to consult_path, notice: "This candidate already has an OGO."
        return
      end
      unless PossibleObservationConsults::ObserveeSelection.ready_for_promote?(
        observer_id: target["responder_company_teammate_id"]
      )
        redirect_to consult_path, alert: "Choose an observer before creating an OGO."
        return
      end

      items = items.map do |item|
        next item unless item["id"].to_s == target_id

        item = item.dup
        item["include"] = true
        item["dismissed_at"] = nil
        item["dismissed_by_company_teammate_id"] = nil
        item["outcome_by_company_teammate_id"] = current_company_teammate&.id
        item
      end
      @consult.replace_extraction_items!(items)

      authorize @consult, :create_draft_observations?
      result = PossibleObservationConsults::BatchCreateDraftObservationsService.call(
        consult: @consult.reload,
        creator: current_company_teammate,
        extraction_ids: [target_id]
      )

      unless result.ok?
        redirect_to consult_path, alert: Array(result.error).join(", ")
        return
      end

      payload = result.value
      if payload[:errors].any?
        redirect_to consult_path, alert: payload[:errors].join(" ")
        return
      end
      if payload[:created].to_i.zero?
        redirect_to consult_path, alert: "Could not create an OGO from this candidate."
        return
      end

      observation = created_observation_for(target_id)

      unless publish
        redirect_to consult_path, notice: "Draft OGO created."
        return
      end

      if observation.nil?
        redirect_to consult_path, notice: "Draft OGO created."
      elsif observation.observer_id == current_company_teammate&.person_id
        observation.publish!
        redirect_to consult_path, notice: "Published OGO created (stakeholder-only; no notifications sent)."
      else
        redirect_to consult_path, alert: "OGO created, but you can only publish OGOs where you are the observer."
      end
    end

    def created_observation_for(target_id)
      item = @consult.reload.extraction_items.find { |i| i[:id].to_s == target_id }
      observation_id = item&.dig(:observation_id)
      observation_id.present? ? Observation.find_by(id: observation_id) : nil
    end

    # One-at-a-time quick dismiss (Dismiss now). Saves the current on-screen state of
    # every row (no promotion) and force-dismisses the targeted row.
    def dismiss_single!(items, target_id)
      matched = false
      items = items.map do |item|
        next item unless item["id"].to_s == target_id

        matched = true
        item["include"] = false
        item["dismissed_at"] = item["dismissed_at"].presence || Time.current.iso8601
        item["dismissed_by_company_teammate_id"] =
          item["dismissed_by_company_teammate_id"].presence || current_company_teammate&.id
        item["outcome_by_company_teammate_id"] = current_company_teammate&.id
        item
      end
      @consult.replace_extraction_items!(items) if items.any?
      redirect_to consult_path, notice: matched ? "Candidate dismissed." : "Candidates saved."
    end

    def save_all!(items)
      if items.empty?
        redirect_to consult_path, alert: "No candidate rows to save."
        return
      end

      invalid_rows = items.select do |item|
        included_item?(item) && item["observation_id"].blank? &&
          !PossibleObservationConsults::ObserveeSelection.ready_for_promote?(
            observer_id: item["responder_company_teammate_id"]
          )
      end
      if invalid_rows.any?
        redirect_to consult_path, alert: "Rows set to Create Draft OGO must have an observer selected."
        return
      end

      items = items.map do |item|
        next item unless included_item?(item) || item["dismissed_at"].present?

        item.merge("outcome_by_company_teammate_id" => current_company_teammate&.id)
      end
      @consult.replace_extraction_items!(items)
      dismissed_count = items.count { |item| item["dismissed_at"].present? }

      promotable = items.any? { |item| included_item?(item) && item["observation_id"].blank? }
      unless promotable
        redirect_to consult_path, notice: saved_notice(dismissed_count)
        return
      end

      authorize @consult, :create_draft_observations?
      result = PossibleObservationConsults::BatchCreateDraftObservationsService.call(
        consult: @consult.reload,
        creator: current_company_teammate
      )

      if result.ok?
        payload = result.value
        notice_parts = []
        notice_parts << "Created #{payload[:created]} draft OGO#{"s" if payload[:created] != 1}." if payload[:created].positive?
        notice_parts << "#{payload[:skipped_already]} already had drafts." if payload[:skipped_already].positive?
        notice_parts << dismissed_summary(dismissed_count) if dismissed_count.positive?
        if payload[:errors].any?
          redirect_to consult_path,
                      alert: [notice_parts.presence&.join(" "), payload[:errors].join(" ")].compact.join(" ")
        elsif notice_parts.empty?
          redirect_to consult_path, notice: "Candidates saved."
        else
          redirect_to consult_path, notice: notice_parts.join(" ")
        end
      else
        redirect_to consult_path, alert: Array(result.error).join(", ")
      end
    end

    def saved_notice(dismissed_count)
      return "Candidates saved." unless dismissed_count.positive?

      "Candidates saved. #{dismissed_summary(dismissed_count)}"
    end

    def dismissed_summary(count)
      "#{count} candidate#{"s" unless count == 1} currently dismissed."
    end

    def load_show_context
      @suggested_teammates = @consult.suggested_teammates.includes(:person)
      @confirmed_teammates = @consult.confirmed_teammates.includes(:person)
      @selectable_teammates = CompanyTeammate
                             .where(organization_id: organization.self_and_descendants.map(&:id))
                             .includes(:person)
                             .sort_by { |tm| tm.person.casual_name.to_s.downcase }
      @observation_type_options = [["Kudos", "kudos"], ["Feedback", "feedback"]]
      @teammates_grouped_for_select = [
        [
          organization.name,
          @selectable_teammates.map { |tm| [tm.person.display_name, tm.id] }
        ]
      ]
      @latest_consultation = OgConsultation.latest_for(
        subject: @consult,
        kind: OgConsultation::KIND_OGO_SEARCH_CONSULT
      )
      @prompt_debug = @consult.prompt_debug?
      @caption_cues = Transcripts::ParseCuesService.call(raw: @consult.source_raw)
      @transcript_cues = @consult.moment_cues
      @speaker_map_labels = @consult.speaker_map_labels
      @cue_annotation_rows = @consult.cue_annotation_rows
      if @prompt_debug && @consult.extraction_items.any?
        # Link candidates to caption atoms (not merged moments) for the debug transcript pane.
        @cue_links_by_item = PossibleObservationConsults::MatchCuesToItems.call(
          cues: @caption_cues,
          items: @consult.extraction_items
        )
        @item_ids_by_cue = Hash.new { |h, k| h[k] = [] }
        @cue_links_by_item.each do |item_id, cue_ids|
          Array(cue_ids).each { |cue_id| @item_ids_by_cue[cue_id] << item_id }
        end
      else
        @cue_links_by_item = {}
        @item_ids_by_cue = {}
      end
    end

    def normalize_speaker_map_param(raw)
      return {} if raw.blank?

      hash =
        case raw
        when ActionController::Parameters then raw.to_unsafe_h
        when Hash then raw
        else {}
        end

      hash.each_with_object({}) do |(label, attrs), memo|
        next if label.blank?

        row =
          if attrs.respond_to?(:permit)
            attrs.permit(:status, :company_teammate_id).to_h
          else
            attrs.to_h
          end
        memo[label.to_s] = row.stringify_keys
      end
    end

    def normalize_items_param(raw)
      return [] if raw.blank?

      stored_by_id = @consult.extraction_items.index_by { |item| item[:id].to_s }

      list =
        case raw
        when ActionController::Parameters
          raw.to_unsafe_h.sort_by { |k, _| k.to_s.to_i }.map(&:last)
        when Hash
          raw.sort_by { |k, _| k.to_s.to_i }.map(&:last)
        else
          []
        end

      list.map do |h|
        rateables = normalize_suggested_rateables_param(
          h.is_a?(ActionController::Parameters) ? h[:suggested_rateables] : h["suggested_rateables"] || h[:suggested_rateables]
        )

        submitted = if h.respond_to?(:permit)
          h.permit(
            :id, :state, :quote, :summary, :short_quote, :full_quote, :kind,
            :speaker_label, :recipient_label, :cue_id,
            :responder_company_teammate_id, :subject_company_teammate_id,
            :observer_unknown, :observee_unknown,
            :suggested_rateable_type, :suggested_rateable_id, :suggested_rating, :suggested_goal_id,
            :suggested_rateable_name, :association_reason, :rating_reason,
            :confidence, :observation_id,
            :dismissed_at, :dismissed_by_company_teammate_id, :outcome_by_company_teammate_id,
            subject_company_teammate_ids: []
          ).to_h.stringify_keys
        else
          h.stringify_keys.except("suggested_rateables")
        end
        submitted["suggested_rateables"] = rateables if rateables

        # Merge submitted values onto the stored item so fields that are hidden or disabled
        # in the form (e.g. observer/subject on non-included rows, or any field on a locked
        # row) are preserved instead of being wiped out on save. Otherwise the item loses
        # its subject and drops out of the per-teammate grouping (appears to vanish).
        stored = stored_by_id[submitted["id"].to_s]
        out = stored ? stored.to_h.stringify_keys.merge(submitted) : submitted

        stored_ids = PossibleObservationConsults::ObserveeSelection.normalize_ids(
          submitted["subject_company_teammate_ids"].presence ||
            stored&.dig(:subject_company_teammate_ids) ||
            stored&.dig("subject_company_teammate_ids")
        )
        resolved = PossibleObservationConsults::ObserveeSelection.resolve(
          select_value: if submitted.key?("subject_company_teammate_id")
                          submitted["subject_company_teammate_id"]
                        else
                          PossibleObservationConsults::ObserveeSelection.select_value(stored_ids)
                        end,
          multi_ids: stored_ids
        )
        out["subject_company_teammate_ids"] = resolved[:ids]
        out["subject_company_teammate_id"] = resolved[:primary]
        out["observer_unknown"] = out["responder_company_teammate_id"].blank?
        out["observee_unknown"] = resolved[:ids].empty? ? false : out["subject_company_teammate_id"].blank?
        # Always persist as a real Array of hashes (never an indexed {"0"=>...} Hash).
        out["suggested_rateables"] = normalize_suggested_rateables_param(
          out["suggested_rateables"]
        ) || []
        apply_state!(out)
        out
      end
    end

    # Form fields arrive as items[n][suggested_rateables][0][...] — an indexed Hash, not an Array.
    # Permitting with suggested_rateables: [:attr] raises TypeError ("wrong element type String").
    # Persisted JSON can also be that indexed Hash; Array(hash) then breaks the show view.
    def normalize_suggested_rateables_param(raw)
      return nil if raw.nil?

      rows =
        case raw
        when ActionController::Parameters
          raw.to_unsafe_h.sort_by { |k, _| k.to_s.to_i }.map(&:last)
        when Hash, ActiveSupport::HashWithIndifferentAccess
          raw.sort_by { |k, _| k.to_s.to_i }.map(&:last)
        when Array
          raw
        else
          []
        end

      rows.filter_map do |row|
        attrs =
          if row.respond_to?(:permit)
            row.permit(
              :rateable_type, :rateable_id, :rateable_name, :suggested_rating, :confidence,
              :association_reason, :rating_reason
            ).to_h
          elsif row.is_a?(Hash)
            row
          end
        next if attrs.blank?

        attrs.stringify_keys.slice(
          "rateable_type", "rateable_id", "rateable_name", "suggested_rating", "confidence",
          "association_reason", "rating_reason"
        )
      end
    end

    STATES = %w[needs_processed included dismissed].freeze

    # Reconcile the row's single tri-state (needs_processed | included | dismissed) into
    # the stored flags. Preserves the original dismissal timestamp/actor on re-save.
    def apply_state!(out)
      state = out.delete("state").to_s
      state = "needs_processed" unless STATES.include?(state)

      out["include"] = (state == "included")

      if state == "dismissed"
        out["dismissed_at"] = out["dismissed_at"].presence || Time.current.iso8601
        out["dismissed_by_company_teammate_id"] =
          out["dismissed_by_company_teammate_id"].presence || current_company_teammate&.id
      else
        out["dismissed_at"] = nil
        out["dismissed_by_company_teammate_id"] = nil
      end
      out
    end
  end
end
