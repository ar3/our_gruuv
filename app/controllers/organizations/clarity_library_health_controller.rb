# frozen_string_literal: true

class Organizations::ClarityLibraryHealthController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  after_action :verify_authorized

  def index
    authorize @organization, :clarity_library_health?
    overview = ClarityLibrary::HealthOverview.new(
      organization: @organization,
      documents: policy_scope(Document)
    ).call
    @spotlight_stats = overview.slice(
      :total_count,
      :healthy_count,
      :warning_count,
      :needs_attention_count
    )
    @groups = overview[:groups]
    @album_counts = overview[:album_counts]
  end
end
