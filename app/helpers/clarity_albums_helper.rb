# frozen_string_literal: true

module ClarityAlbumsHelper
  def clarity_album_audit_created_meta(album)
    first_version = album.versions.reorder(created_at: :asc, id: :asc).first
    [
      paper_trail_whodunnit_casual_name(first_version),
      album.created_at
    ]
  end

  def clarity_album_audit_last_updated_meta(album)
    last_update = album.versions.where(event: "update").reorder(created_at: :desc, id: :desc).first
    if last_update
      [paper_trail_whodunnit_casual_name(last_update), last_update.created_at]
    else
      first_version = album.versions.reorder(created_at: :asc, id: :asc).first
      [paper_trail_whodunnit_casual_name(first_version), album.updated_at]
    end
  end

  def clarity_albums_current_view_name
    return "View Mode" unless action_name

    case action_name
    when "show" then "View Mode"
    when "edit" then "Edit Mode"
    else action_name.to_s.titleize
    end
  end
end
