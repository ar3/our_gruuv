# frozen_string_literal: true

class Organizations::MaapHubController < Organizations::OrganizationNamespaceBaseController
  MAAP_OBJECTS = %i[milestones abilities assignments position].freeze

  before_action :require_authentication
  after_action :verify_authorized

  def show
    authorize @organization, :show?

    @maap_rows = MAAP_OBJECTS.filter_map do |object_key|
      lenses = helpers.object_lens_available_lenses(@organization, object_key)
      next if lenses.empty?

      {
        key: object_key,
        label: helpers.object_lens_object_label(object_key),
        browse_path: helpers.object_lens_path(@organization, object_key, lenses.first),
        lenses: lenses.map { |lens| { key: lens, label: helpers.object_lens_lens_label(lens), path: helpers.object_lens_path(@organization, object_key, lens) } }
      }
    end
  end

  private

  def require_authentication
    return if current_person

    redirect_unauthenticated_to_login!(message: "Please log in to explore MAAP.", flash_key: :alert)
  end
end
