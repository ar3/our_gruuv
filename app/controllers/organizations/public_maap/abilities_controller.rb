class Organizations::PublicMaap::AbilitiesController < Organizations::PublicMaap::BaseController
  def index
    @abilities = Ability
      .unarchived
      .where(company: @organization)
      .includes(:company, :department)
      .ordered
    
    # Group by department for display (nil key = company-level abilities)
    @abilities_by_org = @abilities.group_by(&:department)
  end
  
  def show
    @ability = Ability.find_by_param(params[:id])
    
    unless @ability
      raise ActiveRecord::RecordNotFound, "Ability not found"
    end
    
    # Get public and published observations for this ability
    @observations = @ability.observations
      .public_observations
      .published
      .includes(:observer, :observed_teammates, :observation_ratings)
      .recent

    @public_linked_clarity_documents = @ability.clarity_documents
      .unarchived
      .ordered
      .includes(:owner, :blocks)
      .select(&:publicly_viewable?)
  end
end

