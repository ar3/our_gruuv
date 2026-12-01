# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WeeklyRebuildPgSearchIndexesJob, type: :job do
  describe '#perform' do
    it 'rebuilds all PgSearch indexes via PgSearchHealthService' do
      expect(PgSearchHealthService).to receive(:rebuild_all).and_return(
        rebuilt: true,
        models: {},
        timestamp: Time.current
      )

      described_class.perform_and_get_result
    end
  end
end
