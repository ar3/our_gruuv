# frozen_string_literal: true

module ClarityLibrary
  # Who should see a new Clarity block comment in Something Interesting.
  class BlockCommentInterest
    def self.audience?(comment:, teammate:)
      new(comment: comment, teammate: teammate).audience?
    end

    def initialize(comment:, teammate:)
      @comment = comment
      @teammate = teammate
      @person = teammate&.person
    end

    def audience?
      return false unless @teammate && @person && @comment

      block = @comment.root_commentable
      return false unless block.is_a?(Block)

      document = block.document
      return false unless document
      return false unless Document.viewable_by(@teammate).where(id: document.id).exists?

      owner_audience?(document) || thread_participant?(block)
    end

    private

    def owner_audience?(document)
      case document.owner
      when CompanyTeammate
        document.owner_id == @teammate.id
      when Team
        document.owner.company_teammates.exists?(id: @teammate.id)
      when Department
        Document.department_ids_for_teammate(@teammate).include?(document.owner_id)
      when Organization
        @teammate.can_manage_clarity_library?
      else
        false
      end
    end

    def thread_participant?(block)
      return true if Comment.exists?(commentable: block, creator_id: @person.id)

      Comment.where(creator_id: @person.id, organization_id: @teammate.organization_id).any? do |prior|
        prior.root_commentable == block
      end
    end
  end
end
