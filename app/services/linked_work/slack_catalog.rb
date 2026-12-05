# frozen_string_literal: true

module LinkedWork
  class SlackCatalog
    Result = Struct.new(:success, :lists, :items, :error, keyword_init: true) do
      def success?
        success
      end
    end

    def initialize(teammate:, query: nil)
      @teammate = teammate
      @query = query.to_s.strip.downcase
      @connection = SlackConnection.new(teammate)
      @service = SlackListsService.new(teammate)
    end

    def call
      return Result.new(success: false, lists: [], items: [], error: "Connect Slack to browse Linked Work.") unless @connection.connected?
      return Result.new(success: false, lists: [], items: [], error: "Reconnect Slack to link Lists.") unless @connection.lists_ready?

      lists_result = @service.fetch_lists
      return Result.new(success: false, lists: [], items: [], error: lists_result[:message]) unless lists_result[:success]

      lists = Array(lists_result[:lists])
      lists = lists.select { |list| list_name(list).downcase.include?(@query) } if @query.present?

      items = []
      lists.first(10).each do |list|
        items_result = @service.fetch_items(list["id"])
        next unless items_result[:success]

        Array(items_result[:items]).each do |item|
          snapshot = SlackSnapshot.from_item(item, list: items_result[:list] || list, team_id: @connection.team_id)
          next if @query.present? && !snapshot[:title].downcase.include?(@query) && !list_name(list).downcase.include?(@query)

          items << item.merge("title" => snapshot[:title], "list_id" => list["id"], "list_name" => list_name(list))
        end
      end

      Result.new(success: true, lists: lists.first(25), items: items.first(25))
    end

    private

    def list_name(list)
      list["title"].presence || list["name"].presence || "Untitled Slack List"
    end
  end
end
