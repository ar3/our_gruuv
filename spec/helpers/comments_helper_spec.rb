# frozen_string_literal: true

require "rails_helper"

RSpec.describe CommentsHelper, type: :helper do
  describe "#comment_block_neighbors" do
    it "returns the kept blocks above and below the commented block" do
      organization = create(:organization)
      teammate = create(:teammate, :unassigned_employee, organization: organization)
      document = create(:document, organization: organization, owner: teammate)
      ClarityLibrary::BlockNote::SyncBlocks.call(
        document: document,
        blocks_json: [
          { "id" => "11111111-1111-1111-1111-111111111111", "type" => "paragraph", "content" => [{ "type" => "text", "text" => "Above", "styles" => {} }], "children" => [] },
          { "id" => "22222222-2222-2222-2222-222222222222", "type" => "paragraph", "content" => [{ "type" => "text", "text" => "Middle", "styles" => {} }], "children" => [] },
          { "id" => "33333333-3333-3333-3333-333333333333", "type" => "paragraph", "content" => [{ "type" => "text", "text" => "Below", "styles" => {} }], "children" => [] }
        ]
      )
      middle = document.blocks.find_by!(uuid: "22222222-2222-2222-2222-222222222222")

      previous_block, next_block = helper.comment_block_neighbors(middle)

      expect(previous_block.to_markdown).to include("Above")
      expect(next_block.to_markdown).to include("Below")
    end
  end

  describe "#commentable_medium_summary" do
    it "truncates an ability description" do
      ability = build(:ability, description: "A" * 400)
      summary = helper.commentable_medium_summary(ability)

      expect(summary.length).to be <= CommentsHelper::COMMENTABLE_SUMMARY_LENGTH
      expect(summary).to include("...")
    end
  end
end
