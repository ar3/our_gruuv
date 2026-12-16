# frozen_string_literal: true

module ViewHistoriesHelper
  def view_history_subject_label(record)
    if record.is_a?(Observation)
      story = record.story.to_s.squish
      return story.truncate(80) if story.present?
    end

    paper_trail_subject_label(record)
  end

  def view_history_person_name(person)
    person&.casual_name.presence || person&.display_name.presence || "Unknown"
  end

  def object_audit_created_meta(record)
    first_version = record.respond_to?(:versions) ? record.versions.reorder(created_at: :asc, id: :asc).first : nil
    [
      paper_trail_whodunnit_casual_name(first_version),
      record.created_at
    ]
  end

  def object_audit_last_updated_meta(record)
    last_update = if record.respond_to?(:versions)
                    record.versions.where(event: "update").reorder(created_at: :desc, id: :desc).first
                  end
    if last_update
      [ paper_trail_whodunnit_casual_name(last_update), last_update.created_at ]
    else
      first_version = record.respond_to?(:versions) ? record.versions.reorder(created_at: :asc, id: :asc).first : nil
      [ paper_trail_whodunnit_casual_name(first_version), record.updated_at ]
    end
  end
end
