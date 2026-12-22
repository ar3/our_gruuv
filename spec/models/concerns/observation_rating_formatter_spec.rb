require 'rails_helper'

RSpec.describe ObservationRatingFormatter do
  let(:company) { create(:organization, :company) }
  let(:observation) do
    build(:observation, company: company).tap do |obs|
      obs.observees.build(teammate: create(:teammate, organization: company))
      obs.save!
    end
  end
  let(:ability) { create(:ability, company: company, name: 'Collaboration') }
  let(:assignment) { create(:assignment, company: company, title: 'Own launch') }

  def rate(rateable, rating)
    create(:observation_rating, observation: observation, rateable: rateable, rating: rating)
    observation.observation_ratings.reset
  end

  describe '#format_ratings_by_type_and_level' do
    it 'uses "An" before a word that starts with a vowel (Exceptional)' do
      rate(ability, :strongly_agree)

      sentences = observation.format_ratings_by_type_and_level(format: :html)

      expect(sentences.size).to eq(1)
      expect(sentences.first).to start_with('An <strong>Exceptional</strong> demonstration of ')
      expect(sentences.first).not_to include('A <strong>Exceptional')
    end

    it 'uses "A" before a word that starts with a consonant (Strong)' do
      rate(ability, :agree)

      sentences = observation.format_ratings_by_type_and_level(format: :html)

      expect(sentences.first).to start_with('A <strong>Strong</strong> demonstration of ')
    end

    it 'uses the same article logic for Slack-formatted sentences' do
      rate(assignment, :strongly_agree)
      rate(ability, :disagree)

      sentences = observation.format_ratings_by_type_and_level(format: :slack)

      expect(sentences).to include(a_string_starting_with('An *Exceptional* execution of '))
      expect(sentences).to include(a_string_starting_with('A *Mis-aligned* demonstration of '))
    end
  end

  describe '#label_for_rating' do
    it 'uses "An" for Exceptional and "A" for Strong' do
      exceptional = create(:observation_rating, observation: observation, rateable: ability, rating: :strongly_agree)
      strong = create(:observation_rating, observation: observation, rateable: assignment, rating: :agree)

      expect(observation.label_for_rating(exceptional)).to eq('An Exceptional demonstration of Collaboration')
      expect(observation.label_for_rating(strong)).to eq('A Strong execution of Own launch')
    end
  end

  describe '#rating_phrase_entries_for_sentence' do
    it 'returns the article as part of text_before_name' do
      rate(ability, :strongly_agree)
      rate(assignment, :agree)

      texts = observation.rating_phrase_entries_for_sentence.map { |entry| entry[:text_before_name] }

      expect(texts).to contain_exactly(
        'An Exceptional demonstration of ',
        'A Strong execution of '
      )
    end
  end
end
