# frozen_string_literal: true

require "rails_helper"

RSpec.describe QuickViewHelper, type: :helper do
  describe "#quick_view_folder_count_label" do
    it "shows only the direct count when there are no nested objects" do
      expect(helper.quick_view_folder_count_label(3)).to eq("(3)")
      expect(helper.quick_view_folder_count_label(0, 0)).to eq("(0)")
      expect(helper.quick_view_folder_count_label(5, 5)).to eq("(5)")
    end

    it "shows direct/total when nested folders contribute objects" do
      expect(helper.quick_view_folder_count_label(1, 4)).to eq("(1/4)")
      expect(helper.quick_view_folder_count_label(0, 3)).to eq("(0/3)")
    end
  end
end
