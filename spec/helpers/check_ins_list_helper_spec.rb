# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckInsListHelper, type: :helper do
  describe "#check_ins_list_role_label" do
    it "names the viewer's hat" do
      expect(helper.check_ins_list_role_label(:employee)).to eq("Employee")
      expect(helper.check_ins_list_role_label(:manager)).to eq("Manager")
    end
  end

  describe "#check_ins_list_next_step" do
    it "keeps the next step text when the viewer still owes the item" do
      html = helper.check_ins_list_next_step(next_step: "Complete as Employee", your_side_complete: false)

      expect(html).to eq("Complete as Employee")
    end

    it "pairs a success check with Your side is complete and the waiting line" do
      html = helper.check_ins_list_next_step(
        next_step: "Waiting on Morgan Lee",
        your_side_complete: true
      )

      expect(html).to include("bi-check-circle-fill text-success")
      expect(html).to include("Your side is complete")
      expect(html).to include("Waiting on Morgan Lee")
    end
  end
end
