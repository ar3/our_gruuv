# frozen_string_literal: true

class SlackListUrlParser
  Result = Struct.new(:object_type, :external_id, :parent_external_id, :team_id, keyword_init: true)

  def self.parse(url)
    new(url).parse
  end

  def initialize(url)
    @url = url.to_s.strip
  end

  def parse
    return nil unless @url.include?("slack.com")

    match = @url.match(%r{/lists/(T[A-Z0-9]+)/(F[A-Z0-9]+)}i) || @url.match(%r{/lists/(F[A-Z0-9]+)}i)
    return nil unless match

    team_id = match[1]&.start_with?("T", "t") ? match[1] : nil
    list_id = match[2] || match[1]
    record_id = @url[/[?&]record_id=(Rec[A-Z0-9]+)/i, 1]

    if record_id.present?
      Result.new(object_type: "task", external_id: record_id, parent_external_id: list_id, team_id: team_id)
    else
      Result.new(object_type: "project", external_id: list_id, parent_external_id: nil, team_id: team_id)
    end
  end
end
