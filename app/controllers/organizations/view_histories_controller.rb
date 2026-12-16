# frozen_string_literal: true

class Organizations::ViewHistoriesController < Organizations::OrganizationNamespaceBaseController
  before_action :authenticate_person!
  before_action :set_viewable_record

  after_action :verify_authorized

  def show
    result = ObjectViewHistory::Query.call(record: @viewable, organization: organization)
    @coverage_at = result.coverage_at
    @current_viewers = result.current_viewers
    @all_viewers = result.all_viewers
    render layout: determine_layout
  end

  def not_current
    result = ObjectViewHistory::Query.call(record: @viewable, organization: organization)
    @coverage_at = result.coverage_at
    @never_viewed = result.never_viewed
    @viewed_earlier = result.viewed_earlier
    render layout: determine_layout
  end

  private

  def set_viewable_record
    item_type = params[:item_type].to_s
    item_id = params[:item_id]

    klass = ObjectViewHistory::Catalog.klass_for(item_type)
    raise ActiveRecord::RecordNotFound if klass.blank? || item_id.blank?

    @viewable = ObjectViewHistory::Catalog.find_in_organization(organization, item_type, item_id)
    authorize @viewable, :show?
  end
end
