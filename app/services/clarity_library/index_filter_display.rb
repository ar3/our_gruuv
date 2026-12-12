# frozen_string_literal: true

module ClarityLibrary
  # Turns Clarity Library index query params into grey spotlight-footer pills.
  class IndexFilterDisplay
    NON_FILTER_KEYS = %w[
      view sort spotlight page controller action organization_id id doc
      return_url return_text utf8 authenticity_token commit _method
    ].freeze

    DRAFT_FILTER_LABELS = {
      "all" => "All",
      "publishable" => "Has drafts I can publish"
    }.freeze

    Pill = Struct.new(:key, :label, keyword_init: true)

    def self.pills(params:)
      new(params: params).pills
    end

    def initialize(params:)
      @params = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
      @params = @params.with_indifferent_access
    end

    def pills
      result = []
      result.concat(kind_pills)
      result.concat(draft_pills)
      result.concat(relevant_pills)
      result.concat(album_pills)

      leftover = @params.keys.map(&:to_s) - NON_FILTER_KEYS - %w[drafts relevant kinds album_id unfiled]
      leftover.each do |key|
        value = @params[key]
        next if value.blank?

        result << Pill.new(key: key, label: "#{key.humanize}: #{value}")
      end

      result.presence || [Pill.new(key: "all", label: "All")]
    end

    private

    def draft_pills
      drafts = @params[:drafts].to_s
      return [] if drafts.blank? || drafts == "all"

      [
        Pill.new(
          key: "drafts:#{drafts}",
          label: DRAFT_FILTER_LABELS.fetch(drafts, drafts.humanize)
        )
      ]
    end

    def relevant_pills
      return [] unless @params[:relevant].to_s == "me"

      [Pill.new(key: "relevant", label: "Relevant to me")]
    end

    def album_pills
      pills = []
      if @params[:unfiled].to_s == "1"
        pills << Pill.new(key: "unfiled", label: "Unfiled")
      end
      album_id = @params[:album_id].presence
      if album_id
        album = ClarityAlbum.find_by(id: album_id)
        pills << Pill.new(key: "album_id", label: album&.display_name.presence || "Album #{album_id}")
      end
      pills
    end

    def kind_pills
      kinds = DocumentsIndex.normalize_kinds(@params[:kinds])
      kinds.map do |kind|
        Pill.new(
          key: "kinds:#{kind}",
          label: Document.kind_label(kind)
        )
      end
    end
  end
end
