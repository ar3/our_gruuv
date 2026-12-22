require 'rails_helper'

RSpec.describe 'organizations/observations rating partials', type: :view do
  let(:company) { create(:organization, :company) }
  let(:observation) do
    build(:observation, company: company).tap do |obs|
      obs.observees.build(teammate: create(:teammate, organization: company))
      obs.save!
    end
  end
  let(:ability) { create(:ability, company: company, name: 'Collaboration') }
  let(:assignment) { create(:assignment, company: company, title: 'Own launch') }
  let(:aspiration) { create(:aspiration, company: company, name: 'Work Together') }

  def rating_for(rateable, rating)
    create(:observation_rating, observation: observation, rateable: rateable, rating: rating)
  end

  # Ability and assignment partials render mid-sentence (joined with ", "), so the article stays lowercase.
  it 'renders "an Exceptional" for an ability rated strongly_agree' do
    rating = rating_for(ability, :strongly_agree)
    render partial: 'organizations/observations/ability_rating',
           locals: { observation_rating: rating, include_ability_name: true, organization: company }

    expect(rendered).to include('an <strong>Exceptional</strong> example of demonstrating')
    expect(rendered).not_to include('a <strong>Exceptional</strong>')
  end

  it 'renders "a Strong" for an ability rated agree' do
    rating = rating_for(ability, :agree)
    render partial: 'organizations/observations/ability_rating',
           locals: { observation_rating: rating, include_ability_name: true, organization: company }

    expect(rendered).to include('a <strong>Strong</strong> example of demonstrating')
  end

  it 'renders the article for assignment ratings' do
    rating = rating_for(assignment, :strongly_agree)
    render partial: 'organizations/observations/assignment_rating',
           locals: { observation_rating: rating, include_assignment_name: true, organization: company }

    expect(rendered).to include('an <strong>Exceptional</strong> example of being a ')
  end

  it 'renders a capitalized article for aspiration ratings' do
    rating = rating_for(aspiration, :strongly_agree)
    render partial: 'organizations/observations/aspiration_rating',
           locals: { observation_rating: rating, include_aspiration_name: true, organization: company }

    expect(rendered).to include('An <strong>Exceptional</strong> exemplification of ')
  end

  it 'renders the article when no name is included' do
    rating = rating_for(ability, :strongly_agree)
    render partial: 'organizations/observations/ability_rating', locals: { observation_rating: rating }

    expect(rendered.strip).to eq('an <strong>Exceptional</strong> example')
  end
end
