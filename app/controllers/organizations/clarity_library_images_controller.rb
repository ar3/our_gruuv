# frozen_string_literal: true

class Organizations::ClarityLibraryImagesController < Organizations::OrganizationNamespaceBaseController
  MAX_BYTES = 10.megabytes
  ALLOWED_CONTENT_TYPES = %w[
    image/jpeg
    image/jpg
    image/png
    image/webp
    image/gif
  ].freeze

  before_action :authenticate_person!
  after_action :verify_authorized

  def create
    authorize Document.new(organization: @organization), :create?

    file = params[:file] || params[:image]
    if file.blank?
      return render json: { error: "File is required" }, status: :unprocessable_entity
    end

    content_type = file.content_type.to_s
    unless ALLOWED_CONTENT_TYPES.include?(content_type)
      return render json: { error: "Images must be JPEG, PNG, WebP, or GIF" }, status: :unprocessable_entity
    end

    if file.size.to_i > MAX_BYTES
      return render json: { error: "Images must be under #{MAX_BYTES / 1.megabyte} MB" }, status: :unprocessable_entity
    end

    original_filename = file.original_filename.to_s.presence || "image"
    extension = File.extname(original_filename).presence || content_type_extension(content_type)
    key = "clarity_library/org_#{@organization.id}/#{SecureRandom.uuid}#{extension.downcase}"

    io = file.tempfile
    io.rewind if io.respond_to?(:rewind)

    blob = ActiveStorage::Blob.create_and_upload!(
      io: io,
      filename: original_filename,
      content_type: content_type,
      key: key
    )

    render json: {
      url: rails_blob_url(blob, only_path: true),
      key: blob.key,
      filename: blob.filename.to_s
    }, status: :created
  end

  private

  def content_type_extension(content_type)
    case content_type
    when "image/png" then ".png"
    when "image/webp" then ".webp"
    when "image/gif" then ".gif"
    else ".jpg"
    end
  end
end
