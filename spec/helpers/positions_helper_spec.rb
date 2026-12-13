require 'rails_helper'

RSpec.describe PositionsHelper, type: :helper do
  let(:organization) { create(:organization, :company) }

  describe 'index path helpers' do
    before do
      allow(helper).to receive(:request).and_return(
        instance_double(ActionDispatch::Request, query_parameters: {
          "view" => "table",
          "sort" => "name",
          "spotlight" => "none"
        })
      )
    end

    it 'preserves params when changing spotlight' do
      path = helper.positions_index_path_with(organization, spotlight: "high_assignment_count")
      expect(path).to include("spotlight=high_assignment_count")
      expect(path).to include("view=table")
      expect(path).to include("sort=name")
    end

    it 'clears titles_position_count for All' do
      path = helper.positions_titles_position_count_path(organization, nil)
      expect(path).not_to include("titles_position_count")
      expect(path).to include("view=table")
    end

    it 'sets has_assignments for with' do
      path = helper.positions_has_assignments_path(organization, "with")
      expect(path).to include("has_assignments=with")
    end

    it 'builds direction toggle path' do
      path = helper.position_index_direction_toggle_path(organization, "name", "asc")
      expect(path).to include("direction=desc")
      expect(path).to include("sort=name")
    end
  end

  describe '#milestone_level_display' do
    it 'returns "Demonstrated" for level 1' do
      expect(helper.milestone_level_display(1)).to eq('Demonstrated')
    end

    it 'returns "Advanced" for level 2' do
      expect(helper.milestone_level_display(2)).to eq('Advanced')
    end

    it 'returns "Expert" for level 3' do
      expect(helper.milestone_level_display(3)).to eq('Expert')
    end

    it 'returns "Coach" for level 4' do
      expect(helper.milestone_level_display(4)).to eq('Coach')
    end

    it 'returns "Industry-Recognized" for level 5' do
      expect(helper.milestone_level_display(5)).to eq('Industry-Recognized')
    end

    it 'returns "Unknown" for invalid level' do
      expect(helper.milestone_level_display(0)).to eq('Unknown')
      expect(helper.milestone_level_display(6)).to eq('Unknown')
    end
  end
end

