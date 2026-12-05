# frozen_string_literal: true

class SlackListsService
  def initialize(teammate)
    @connection = LinkedWork::SlackConnection.new(teammate)
  end

  def lists_ready?
    @connection.lists_ready?
  end

  def needs_reconnect?
    @connection.needs_reconnect?
  end

  def fetch_lists
    return failure("Reconnect Slack to link Lists.") unless lists_ready?

    files = []
    page = 1
    loop do
      result = slack_get("files.list", types: "lists", count: 100, page: page)
      return result unless result[:success]

      files.concat(Array(result[:data]["files"]))
      pages = result[:data].dig("paging", "pages").to_i
      break if pages <= page

      page += 1
    end

    { success: true, lists: files }
  end

  def fetch_list(list_id)
    return failure("Reconnect Slack to link Lists.") unless lists_ready?

    result = slack_get("files.info", file: list_id)
    return result unless result[:success]

    { success: true, list: result[:data]["file"] }
  end

  def fetch_items(list_id, archived: false)
    return failure("Reconnect Slack to link Lists.") unless lists_ready?

    items = []
    cursor = nil
    list = nil
    loop do
      params = { list_id: list_id, limit: 100, include_list: true, archived: archived }
      params[:cursor] = cursor if cursor.present?
      result = slack_post("slackLists.items.list", params)
      return result unless result[:success]

      list ||= result[:data]["list"]
      items.concat(Array(result[:data]["items"]))
      cursor = result[:data].dig("response_metadata", "next_cursor").presence
      break if cursor.blank?
    end

    { success: true, items: items, list: list }
  end

  def fetch_item(list_id, item_id)
    return failure("Reconnect Slack to link Lists.") unless lists_ready?

    result = slack_post("slackLists.items.info", list_id: list_id, id: item_id, include_list: true)
    return result unless result[:success]

    item = result[:data]["record"] || result[:data]["item"]
    { success: true, item: item, list: result[:data]["list"] }
  end

  private

  def slack_get(method, params)
    response = HTTP.auth("Bearer #{@connection.token}").get("https://slack.com/api/#{method}", params: params)
    parse_response(response, method)
  rescue StandardError => e
    failure("Failed to connect to Slack: #{e.message}")
  end

  def slack_post(method, params)
    response = HTTP.auth("Bearer #{@connection.token}").headers("Content-Type" => "application/json; charset=utf-8")
                    .post("https://slack.com/api/#{method}", json: params)
    parse_response(response, method)
  rescue StandardError => e
    failure("Failed to connect to Slack: #{e.message}")
  end

  def parse_response(response, method)
    data = JSON.parse(response.body.to_s)
    if data["ok"]
      { success: true, data: data }
    else
      message = data["error"] == "missing_scope" ? "Reconnect Slack to link Lists." : (data["error"] || "Slack #{method} failed")
      failure(message)
    end
  rescue JSON::ParserError
    failure("Slack #{method} returned an unreadable response.")
  end

  def failure(message)
    { success: false, error: message, message: message }
  end
end
