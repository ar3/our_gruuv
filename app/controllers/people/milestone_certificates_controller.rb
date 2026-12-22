# frozen_string_literal: true

class People::MilestoneCertificatesController < ApplicationController
  after_action :verify_authorized

  def show
    @person = Person.find(params[:person_id])
    @teammate_milestone = TeammateMilestone
      .joins(:company_teammate)
      .where(teammates: { person_id: @person.id })
      .includes(:ability, milestone_award: { cosigning_teammate: :person }, certifying_teammate: :person)
      .find(params[:id])

    unless policy(@teammate_milestone).public_certificate?
      redirect_private_certificate!
      return
    end

    authorize @teammate_milestone, :public_certificate?

    if current_person.nil?
      MilestoneCertificates::EventTracker.track_anonymous_view(
        teammate_milestone: @teammate_milestone,
        request: request
      )
    end

    @certificate = MilestoneCertificates::Context.new(
      milestone: @teammate_milestone,
      public_view: true,
      visible_to: ->(m) { policy(m).show? }
    )
    @can_view_details = policy(@teammate_milestone).show?

    render layout: 'application'
  end

  def track_event
    @person = Person.find(params[:person_id])
    @teammate_milestone = TeammateMilestone
      .joins(:company_teammate)
      .where(teammates: { person_id: @person.id })
      .find(params[:id])

    authorize @teammate_milestone, :public_certificate?

    tracked = MilestoneCertificates::EventTracker.track_share_action(
      teammate_milestone: @teammate_milestone,
      action: params[:event_action],
      actor_person: current_person
    )
    head(tracked ? :accepted : :unprocessable_entity)
  end

  private

  def redirect_private_certificate!
    skip_authorization
    if policy(@teammate_milestone).show?
      redirect_to certificate_organization_teammate_milestone_path(@teammate_milestone.teammate.organization, @teammate_milestone),
                  notice: "This certificate isn't public, so here's the internal certificate."
    else
      raise ActiveRecord::RecordNotFound
    end
  end
end
