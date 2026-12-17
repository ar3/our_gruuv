# frozen_string_literal: true

module Mcp
  # Builds an MCP::Server whose tools are 1:1 with AgentTools::Registry.
  class ServerFactory
    SERVER_NAME = "ourgruuv"
    SERVER_VERSION = "1.0.0"
    INSTRUCTIONS = <<~TEXT.freeze
      OurGruuv MCP: query teammates, goals, assignments, abilities, positions, titles,
      observations (OGOs), Clarity Library docs, sitemap pages, and org search as the authenticated teammate.
      Prefer path values from tool results over numeric ids. Use list_sitemap for
      navigation / where-to-go answers; do not invent pages. When asked how to award
      a milestone, call list_milestone_award_destinations(query) with the user's question.
      Ranking: if no employee is named, explain and ask who; if the named employee has
      no earned milestones yet, send them to calibration_path first; if employee and
      ability are both named, link teammate_ability_path first, then grow_by_abilities_path;
      if only the employee is named, link grow_by_abilities_path; mention Bulk award
      milestones last as a manager override. If can_award_milestone is false, still
      explain the path and say the asker cannot award that person. Do not invent Grow
      by Abilities, calibration, or teammate+ability paths. list_teammates and
      search_organization people hits may include those growth/award fields. list_goals rows include
      owned_by_me, created_by_me, and owner details; optional filters AND together.
      List tools paginate with limit (1–50) + offset; responses include count, limit,
      offset, total_count, has_more, and next_offset — pass next_offset as offset to
      continue. list_assignments / list_abilities / list_positions / list_titles default
      to detail=expensive (full body fields); pass detail=minimal (name/title+path only)
      to save tokens on large pages. Positions carry Assignments (required/suggested +
      energy); Titles do not — title search hits include carries_assignments: false.
      Title path_clarity is clear if end_cap or has outbound TitlePath (inbound-only is
      missing). get_position includes per-Assignment ability levels and required_abilities
      rollup (direct + required Assignments); nested ability rows are level+path only —
      use get_ability for milestone prose. get_assignment / get_ability load one record
      by path and include compact reverse usage (positions for an assignment; assignments
      + requiring positions for an ability). For paginated reverse browse use
      list_positions(assignment_path=..., assignment_link=required|suggested|all) or
      list_assignments(ability_path=...). list_observations returns thin story previews;
      filter with timeframe / rateable_path / observation_type. get_observation hydrates
      one OGO (full story, observer/observees, ratings with rateable paths).       create_draft_observation never publishes. create_draft_goal creates an unstarted draft
      (owner_path required; optional parent_goal_paths); goal_type progressive_outcome parses
      Commit/Stretch/Transform from the title (optional progressive_create_mode=expand_now).
      start_goal activates it (optional confidence_percentage). advance_progressive_aim hits the
      current aim and creates the next linked aim (MCP: change_token → confirm_goal_change).
      propose_goal_update previews field/parent changes (Progressive Outcome structured
      fields draft-only); set_current_week_goal_confidence
      on MCP returns a change_token preview — call confirm_goal_change to apply.
      0% or 100% confidence completes the goal (Learnings optional; late vs on-time inferred from dates).
      mint_feedback_link finds or creates a Feedback Request for observer→observed + topics and
      returns answer_url / public_answer_url (no send). External observers get /f/:token.
      list_clarity_documents / get_clarity_document return only docs you can see. get includes
      published markdown, BlockNote blocks with ids, your own dirty draft, and source fields.
      Before create, call find_clarity_document_matches. Viewable matches may include title/path.
      A hidden source match warns that the source is claimed and never returns title, path, or content.
      create_draft_clarity_document makes a live owner-only doc and cannot set viewer. Optional
      source_system/source_id/source_url; reuse a viewable unarchived source match without changing
      content. Optional album_paths file the new doc. Draft body writes must be BlockNote JSON
      with existing ids kept; markdown is read-only. update_clarity_document_draft never publishes.
      add_clarity_document_link adds a see-both link and never unlinks.
      list_clarity_albums / get_clarity_album expose the album tree. create_clarity_album errors if
      an active sibling already has that name. file_clarity_document files or unfiles one doc.
      archive_clarity_document soft-archives or unarchives one doc (archived required true/false; same
      archive permission as the app). Archived docs disappear from list/get until unarchived.
    TEXT

    def self.build(agent_tools_context:)
      new(agent_tools_context: agent_tools_context).build
    end

    def initialize(agent_tools_context:)
      @agent_tools_context = agent_tools_context
    end

    def build
      MCP::Server.new(
        name: SERVER_NAME,
        title: "OurGruuv",
        version: SERVER_VERSION,
        instructions: INSTRUCTIONS,
        tools: tool_classes,
        server_context: { agent_tools_context: @agent_tools_context }
      )
    end

    private

    def tool_classes
      AgentTools::Registry.tool_names.map { |name| define_tool(name) }
    end

    def define_tool(name)
      schema = AgentTools::Registry.input_schema_for(name) || { type: "object", properties: {} }
      description = AgentTools::Registry.description_for(name) || name
      write = AgentTools::Registry.write_tool?(name)

      MCP::Tool.define(
        name: name,
        title: AgentTools::Registry.title_for(name) || name,
        description: description,
        input_schema: schema,
        annotations: {
          read_only_hint: !write,
          destructive_hint: write,
          idempotent_hint: !write
        }
      ) do |server_context:, **args|
        context = server_context && server_context[:agent_tools_context]
        if context.nil?
          MCP::Tool::Response.new(
            [{ type: "text", text: JSON.pretty_generate({ ok: false, error: "Missing auth context", error_code: "not_authorized" }) }],
            error: true
          )
        else
          Mcp::ToolBridge.call(tool_name: name, context: context, **args)
        end
      end
    end
  end
end
