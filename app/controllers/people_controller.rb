class PeopleController < ApplicationController
  before_action :require_login, except: [:public]
  after_action :verify_authorized
  
  helper_method :person

  def public
    authorize person, policy_class: PersonPolicy
    # Public view - showcase public observations and milestones across all organizations
    # Use unauthenticated layout
    
    # Get all world-public observations where this person is observed (across all organizations)
    teammate_ids = person.teammates.pluck(:id)
    @public_observations = if teammate_ids.any?
      Observation.public_observations
        .joins(:observees)
        .where(observees: { teammate_id: teammate_ids })
        .published
        .includes(:observer, :observed_teammates)
        .order(observed_at: :desc)
        .decorate
    else
      Observation.none.decorate
    end
    
    # Get all milestones with public_profile_published_at across all organizations
    @milestones = if person.teammates.exists?
      TeammateMilestone.joins(:company_teammate)
        .where(teammates: { person: person })
        .public_profile_published
        .includes(:ability, certifying_teammate: :person)
        .order(attained_at: :desc)
    else
      TeammateMilestone.none
    end

    load_public_linked_clarity_documents
    
    render layout: 'application'
  end

  def connect_google_identity
    authorize person, policy_class: PersonPolicy
    redirect_to "/auth/google_oauth2", data: { turbo: false }
  end

  def disconnect_identity
    authorize current_person, policy_class: PersonPolicy
    identity = current_person.person_identities.find(params[:id])

    unless current_person.can_disconnect_identity?(identity)
      redirect_to identities_redirect_path, alert: 'Cannot disconnect this account. Please add another Google account first.'
      return
    end

    if identity.destroy
      redirect_to identities_redirect_path, notice: 'Account disconnected successfully!'
    else
      redirect_to identities_redirect_path, alert: 'Failed to disconnect account. Please try again.'
    end
  rescue ActiveRecord::RecordNotFound
    redirect_to identities_redirect_path, alert: 'Account not found.'
  end

  def person
    @person ||= if action_name == 'public' && params[:id].present?
                  Person.find(params[:id])
                else
                  current_person
                end
  end

  private

  def load_public_linked_clarity_documents
    teammate_ids = person.teammates.pluck(:id)
    linked = if teammate_ids.any?
      Document.unarchived
        .joins(:document_links)
        .where(document_links: { linkable_type: "CompanyTeammate", linkable_id: teammate_ids })
        .ordered
        .includes(:organization, :owner, :blocks)
        .distinct
        .to_a
    else
      []
    end
    @public_linked_clarity_documents = linked.select(&:publicly_viewable?)
  end

  def identities_redirect_path
    organization_company_teammate_path(current_organization, current_company_teammate)
  end

  def require_login
    unless current_person
      redirect_unauthenticated_to_login!(message: 'Please log in to access your profile', flash_key: :alert)
    end
  end
end 