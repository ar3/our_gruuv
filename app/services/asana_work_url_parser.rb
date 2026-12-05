# frozen_string_literal: true

class AsanaWorkUrlParser
  Result = Struct.new(:object_type, :external_id, :project_id, keyword_init: true)

  def self.parse(url)
    new(url).parse
  end

  def initialize(url)
    @url = url.to_s.strip
  end

  def parse
    return nil unless @url.include?("asana.com")

    if (task_id = @url[%r{/task/(\d+)}, 1])
      return Result.new(object_type: "task", external_id: task_id, project_id: project_id_from_url)
    end

    if (match = @url.match(%r{app\.asana\.com/0/(\d+)/(\d+)}))
      project_id, second_id = match[1], match[2]
      if project_id == "0" || second_id != project_id
        return Result.new(object_type: "task", external_id: second_id, project_id: project_id == "0" ? nil : project_id)
      end
    end

    project_id = project_id_from_url
    return Result.new(object_type: "project", external_id: project_id, project_id: project_id) if project_id.present?

    nil
  end

  private

  def project_id_from_url
    AsanaUrlParser.extract_project_id(@url)
  end
end
