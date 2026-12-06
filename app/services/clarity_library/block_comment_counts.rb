# frozen_string_literal: true

module ClarityLibrary
  # Unresolved comment counts for published (or discarded) blocks, including replies.
  class BlockCommentCounts
    def self.call(blocks)
      new(blocks).call
    end

    def initialize(blocks)
      @blocks = Array(blocks)
    end

    def call
      ids = @blocks.map(&:id)
      return {} if ids.empty?

      counts = Hash.new(0)
      Comment.where(commentable_type: "Block", commentable_id: ids).unresolved.find_each do |root|
        counts[root.commentable_id] += 1 + root.descendants.unresolved.count
      end
      counts
    end
  end
end
