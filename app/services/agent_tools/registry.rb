# frozen_string_literal: true

module AgentTools
  # Single catalog of stable tool names → classes. MCP adapters map 1:1 to {.invoke}.
  module Registry
    # Class names as strings avoid Zeitwerk circular loads at boot.
    TOOLS = {
      "list_teammates" => "AgentTools::ListTeammates",
      "list_milestone_award_destinations" => "AgentTools::ListMilestoneAwardDestinations",
      "list_goals" => "AgentTools::ListGoals",
      "list_assignments" => "AgentTools::ListAssignments",
      "list_abilities" => "AgentTools::ListAbilities",
      "list_positions" => "AgentTools::ListPositions",
      "get_position" => "AgentTools::GetPosition",
      "get_assignment" => "AgentTools::GetAssignment",
      "get_ability" => "AgentTools::GetAbility",
      "list_titles" => "AgentTools::ListTitles",
      "get_title" => "AgentTools::GetTitle",
      "list_observations" => "AgentTools::ListObservations",
      "get_observation" => "AgentTools::GetObservation",
      "list_sitemap" => "AgentTools::ListSitemap",
      "list_clarity_documents" => "AgentTools::ListClarityDocuments",
      "get_clarity_document" => "AgentTools::GetClarityDocument",
      "find_clarity_document_matches" => "AgentTools::FindClarityDocumentMatches",
      "list_clarity_albums" => "AgentTools::ListClarityAlbums",
      "get_clarity_album" => "AgentTools::GetClarityAlbum",
      "search_organization" => "AgentTools::SearchOrganization",
      "create_draft_observation" => "AgentTools::CreateDraftObservation",
      "create_draft_clarity_document" => "AgentTools::CreateDraftClarityDocument",
      "update_clarity_document_draft" => "AgentTools::UpdateClarityDocumentDraft",
      "add_clarity_document_link" => "AgentTools::AddClarityDocumentLink",
      "create_clarity_album" => "AgentTools::CreateClarityAlbum",
      "file_clarity_document" => "AgentTools::FileClarityDocument",
      "archive_clarity_document" => "AgentTools::ArchiveClarityDocument",
      "create_draft_goal" => "AgentTools::CreateDraftGoal",
      "start_goal" => "AgentTools::StartGoal",
      "propose_goal_update" => "AgentTools::ProposeGoalUpdate",
      "confirm_goal_change" => "AgentTools::ConfirmGoalChange",
      "advance_progressive_aim" => "AgentTools::AdvanceProgressiveAim",
      "set_current_week_goal_confidence" => "AgentTools::SetCurrentWeekGoalConfidence",
      "create_seat_suggestion_bundle" => "AgentTools::CreateSeatSuggestionBundle",
      "create_assignment_suggestion_bundle" => "AgentTools::CreateAssignmentSuggestionBundle",
      "create_ability_suggestion_bundle" => "AgentTools::CreateAbilitySuggestionBundle",
      "mint_feedback_link" => "AgentTools::MintFeedbackLink"
    }.freeze

    WRITE_TOOLS = %w[
      create_draft_observation
      create_draft_clarity_document
      update_clarity_document_draft
      add_clarity_document_link
      create_clarity_album
      file_clarity_document
      archive_clarity_document
      create_draft_goal
      start_goal
      propose_goal_update
      confirm_goal_change
      advance_progressive_aim
      set_current_week_goal_confidence
      create_seat_suggestion_bundle
      create_assignment_suggestion_bundle
      create_ability_suggestion_bundle
      mint_feedback_link
    ].freeze

    MAAP_SUGGESTION_WRITE_TOOLS = %w[
      create_seat_suggestion_bundle
      create_assignment_suggestion_bundle
      create_ability_suggestion_bundle
    ].freeze

    # JSON Schema–style input schemas for MCP and other machine clients.
    INPUT_SCHEMAS = {
      "list_teammates" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional name/email filter" },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 }
        },
        additionalProperties: false
      },
      "list_milestone_award_destinations" => {
        type: "object",
        properties: {
          query: {
            type: "string",
            description: "Required award question or employee/ability names. Destinations stay empty when no employee is named."
          }
        },
        required: ["query"],
        additionalProperties: false
      },
      "list_goals" => {
        type: "object",
        properties: {
          needing_check_in: {
            type: "boolean",
            description: "If true, only goals needing a current-week confidence check (AND with other filters)"
          },
          owned_by_me: {
            type: "boolean",
            description: "If true, only goals owned by you (owner_type CompanyTeammate + your teammate id)"
          },
          created_by_me: {
            type: "boolean",
            description: "If true, only goals you created (can combine with owned_by_me)"
          },
          everyone_in_company: {
            type: "boolean",
            description: "If true, only goals with privacy_level everyone_in_company"
          },
          my_relevant_goals: {
            type: "boolean",
            description: "If true, active goals that are company-visible or owned by you"
          },
          owner_type: {
            type: "string",
            enum: %w[CompanyTeammate Organization Department Team Company],
            description: "Filter by polymorphic owner type (Company maps to Organization). Use with owner_path or owner_id."
          },
          owner_path: {
            type: "string",
            description: "Path of the owner from tool results (teammate/department/team/organization path)"
          },
          owner_id: {
            type: "integer",
            description: "Owner id when owner_path is unavailable; requires owner_type"
          },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 }
        },
        additionalProperties: false
      },
      "list_sitemap" => {
        type: "object",
        properties: {},
        additionalProperties: false
      },
      "list_assignments" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional title/body text filter" },
          ability_path: {
            type: "string",
            description: "Optional ability path — only assignments that require this ability (reverse lookup)"
          },
          ability_id: { type: "integer", description: "Optional ability id when ability_path unavailable" },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 },
          detail: {
            type: "string",
            enum: %w[expensive minimal],
            description: "Field depth. expensive (default): tagline, handbook_documents (title/path/kind), outcomes. handbook and required_activities blobs are always nil (hidden). minimal: title+path only — use to save tokens on large pages."
          }
        },
        additionalProperties: false
      },
      "list_abilities" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional name/description/milestone text filter" },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 },
          detail: {
            type: "string",
            enum: %w[expensive minimal],
            description: "Field depth. expensive (default): description + milestone_1–5 (null if empty). minimal: name+path only — use to save tokens on large pages."
          }
        },
        additionalProperties: false
      },
      "list_positions" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional display name / title / level filter" },
          title_path: {
            type: "string",
            description: "Optional title path — only positions under that title (level variants)"
          },
          title_id: { type: "integer", description: "Optional title id when title_path unavailable" },
          assignment_path: {
            type: "string",
            description: "Optional assignment path — positions that hold this assignment (reverse lookup)"
          },
          assignment_id: { type: "integer", description: "Optional assignment id when assignment_path unavailable" },
          assignment_link: {
            type: "string",
            enum: %w[required suggested all],
            description: "With assignment_path/id: required (default), suggested, or all"
          },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 },
          detail: {
            type: "string",
            enum: %w[expensive minimal],
            description: "expensive (default): nested Assignments with assignment_type + energy. minimal: identity + title link only — use to save tokens."
          }
        },
        additionalProperties: false
      },
      "get_position" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Position path from tool results (preferred)" },
          position_path: { type: "string", description: "Alias for path" },
          position_id: { type: "integer", description: "Id when path unavailable" }
        },
        additionalProperties: false
      },
      "get_assignment" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Assignment path from tool results (preferred)" },
          assignment_path: { type: "string", description: "Alias for path" },
          assignment_id: { type: "integer", description: "Id when path unavailable" }
        },
        additionalProperties: false
      },
      "get_ability" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Ability path from tool results (preferred)" },
          ability_path: { type: "string", description: "Alias for path" },
          ability_id: { type: "integer", description: "Id when path unavailable" }
        },
        additionalProperties: false
      },
      "list_titles" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional external_title filter" },
          department_path: {
            type: "string",
            description: "Optional department path — titles in that department and descendants"
          },
          department_id: { type: "integer", description: "Optional department id when path unavailable" },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 },
          detail: {
            type: "string",
            enum: %w[expensive minimal],
            description: "expensive (default): child positions + inbound/outbound TitlePath edges. minimal: identity + end_cap/path_clarity/department — use to save tokens."
          }
        },
        additionalProperties: false
      },
      "get_title" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Title path from tool results (preferred)" },
          title_path: { type: "string", description: "Alias for path" },
          title_id: { type: "integer", description: "Id when path unavailable" }
        },
        additionalProperties: false
      },
      "list_observations" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional story text filter" },
          timeframe: {
            type: "string",
            enum: %w[this_week this_month this_quarter last_45_days last_90_days this_year between],
            description: "Optional observed_at window. Use between with timeframe_start_date and timeframe_end_date."
          },
          timeframe_start_date: {
            type: "string",
            description: "YYYY-MM-DD start when timeframe=between"
          },
          timeframe_end_date: {
            type: "string",
            description: "YYYY-MM-DD end when timeframe=between"
          },
          rateable_path: {
            type: "string",
            description: "Optional Ability/Assignment/Aspiration path — only OGOs that rate that object"
          },
          rateable_type: {
            type: "string",
            enum: %w[Ability Assignment Aspiration],
            description: "Optional when rateable_path unavailable; use with rateable_id"
          },
          rateable_id: {
            type: "integer",
            description: "Optional rateable id when rateable_path unavailable; requires rateable_type"
          },
          observation_type: {
            type: "string",
            enum: %w[kudos feedback quick_note generic],
            description: "Optional observation type filter"
          },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 }
        },
        additionalProperties: false
      },
      "get_observation" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Observation path from tool results (preferred)" },
          observation_path: { type: "string", description: "Alias for path" },
          observation_id: { type: "integer", description: "Id when path unavailable" }
        },
        additionalProperties: false
      },
      "list_clarity_documents" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Optional published title/body/kind/album/owner/link filter" },
          kind: { type: "string", description: "Optional document kind" },
          album_path: { type: "string", description: "Optional album path from tool results" },
          owner_path: { type: "string", description: "Optional owner path (teammate/team/department/organization)" },
          linked_path: { type: "string", description: "Optional linked object path" },
          limit: { type: "integer", description: "Page size (1–50)", minimum: 1, maximum: 50 },
          offset: { type: "integer", description: "Rows to skip (default 0). Use next_offset from prior response when has_more.", minimum: 0 }
        },
        additionalProperties: false
      },
      "get_clarity_document" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Clarity document path from tool results (preferred)" },
          document_path: { type: "string", description: "Alias for path" },
          document_id: { type: "integer", description: "Id when path unavailable" }
        },
        additionalProperties: false
      },
      "find_clarity_document_matches" => {
        type: "object",
        properties: {
          source_system: { type: "string", description: "Optional source system, e.g. guru" },
          source_id: { type: "string", description: "Optional source id; pair with source_system" },
          source_url: { type: "string", description: "Optional source URL" },
          title: { type: "string", description: "Optional title to match against viewable docs and your draft" },
          body: { type: "string", description: "Optional body snippet to match against viewable docs and your draft" },
          limit: { type: "integer", description: "Max matches (default 20)", minimum: 1, maximum: 50 }
        },
        additionalProperties: false
      },
      "list_clarity_albums" => {
        type: "object",
        properties: {},
        additionalProperties: false
      },
      "get_clarity_album" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Album path from tool results (preferred)" },
          album_path: { type: "string", description: "Alias for path" }
        },
        additionalProperties: false
      },
      "create_draft_clarity_document" => {
        type: "object",
        properties: {
          title: { type: "string", description: "Document title (required)" },
          kind: { type: "string", description: "Document kind; default how_to" },
          owner_path: { type: "string", description: "Optional owner path; default current teammate" },
          owner_key: { type: "string", description: "Optional owner key such as CompanyTeammate_12" },
          blocks: {
            type: "array",
            description: "Optional BlockNote JSON blocks. Stored on the caller's draft, not published."
          },
          link_path: { type: "string", description: "Optional object path to link after create" },
          source_system: { type: "string", description: "Optional source system, e.g. guru" },
          source_id: { type: "string", description: "Optional source id. Unarchived org uniqueness with source_system." },
          source_url: { type: "string", description: "Optional source URL" },
          album_paths: {
            type: "array",
            description: "Optional album paths to file the new document into. Caller must be allowed to file."
          }
        },
        required: ["title"],
        additionalProperties: false
      },
      "update_clarity_document_draft" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Clarity document path (required)" },
          document_path: { type: "string", description: "Alias for path" },
          title: { type: "string" },
          kind: { type: "string" },
          owner_path: { type: "string" },
          owner_key: { type: "string" },
          viewer_key: { type: "string", description: "Draft viewer key. Does not publish." },
          blocks: {
            type: "array",
            description: "Full BlockNote JSON block list. Keep existing block ids. Markdown is not accepted."
          }
        },
        additionalProperties: false
      },
      "add_clarity_document_link" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Clarity document path (required)" },
          document_path: { type: "string", description: "Alias for path" },
          link_path: { type: "string", description: "Object path to link (required)" }
        },
        required: ["link_path"],
        additionalProperties: false
      },
      "create_clarity_album" => {
        type: "object",
        properties: {
          name: { type: "string", description: "Album name (required). Unique among active siblings, ignoring case." },
          parent_album_path: { type: "string", description: "Optional parent album path" }
        },
        required: ["name"],
        additionalProperties: false
      },
      "file_clarity_document" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Clarity document path (required)" },
          document_path: { type: "string", description: "Alias for path" },
          album_path: { type: "string", description: "Album path (required)" },
          filed: { type: "boolean", description: "true to file, false to unfile. Default true." }
        },
        required: ["album_path"],
        additionalProperties: false
      },
      "archive_clarity_document" => {
        type: "object",
        properties: {
          path: { type: "string", description: "Clarity document path (required)" },
          document_path: { type: "string", description: "Alias for path" },
          archived: {
            type: "boolean",
            description: "true to soft-archive, false to unarchive. Required; no default."
          }
        },
        required: ["archived"],
        additionalProperties: false
      },
      "search_organization" => {
        type: "object",
        properties: {
          query: { type: "string", description: "Search query (required)" },
          detail: {
            type: "string",
            enum: %w[expensive minimal],
            description: "Field depth for assignment/ability hits. expensive (default) includes body fields; minimal is name/title+path."
          }
        },
        required: ["query"],
        additionalProperties: false
      },
      "create_draft_observation" => {
        type: "object",
        properties: {
          observee_path: {
            type: "string",
            description: "Path from list/search tools, e.g. /organizations/.../company_teammates/.../internal"
          },
          story: { type: "string", description: "Optional draft story" },
          observation_type: {
            type: "string",
            enum: %w[kudos feedback quick_note],
            description: "Defaults to feedback"
          },
          privacy_level: {
            type: "string",
            description: "Privacy enum; default observed_and_managers"
          },
          goal_path: { type: "string", description: "Optional goal path from tool results" }
        },
        required: ["observee_path"],
        additionalProperties: false
      },
      "create_draft_goal" => {
        type: "object",
        properties: {
          title: { type: "string", description: "Goal title (required)" },
          owner_path: {
            type: "string",
            description: "Path of the owner (org/department/team/teammate) from tool results. Prefer over owner_id."
          },
          owner_type: {
            type: "string",
            enum: %w[CompanyTeammate Organization Department Team Company],
            description: "Owner type when using owner_id, or to disambiguate owner_path"
          },
          owner_id: { type: "integer", description: "Owner id when owner_path unavailable; requires owner_type" },
          goal_type: {
            type: "string",
            enum: %w[inspirational_objective qualitative_key_result quantitative_key_result progressive_outcome stepping_stone_activity],
            description: "Defaults to inspirational_objective. Use progressive_outcome for Commit/Stretch/Transform ladders."
          },
          progressive_create_mode: {
            type: "string",
            enum: %w[progressive expand_now],
            description: "For progressive_outcome: progressive (single aim, default) or expand_now (parent + 3 children)."
          },
          description: { type: "string", description: "Optional description" },
          most_likely_target_date: { type: "string", description: "Optional ISO date (stretch / most likely)" },
          earliest_target_date: { type: "string", description: "Optional ISO date (transform / earliest)" },
          latest_target_date: { type: "string", description: "Optional ISO date (commit / latest)" },
          initial_confidence: {
            type: "string",
            enum: %w[commit stretch transform],
            description: "Optional starting confidence band (not a weekly check-in %)"
          },
          privacy_level: { type: "string", description: "Optional privacy; defaults from owner type" },
          parent_goal_paths: {
            type: "array",
            items: { type: "string" },
            description: "Optional parent goal paths (0..n). Company goals often have none; dept/team usually have parents."
          }
        },
        required: ["title", "owner_path"],
        additionalProperties: false
      },
      "advance_progressive_aim" => {
        type: "object",
        properties: {
          goal_path: {
            type: "string",
            description: "Progressive Outcome goal path. On MCP returns change_token; confirm_goal_change applies."
          }
        },
        required: ["goal_path"],
        additionalProperties: false
      },
      "start_goal" => {
        type: "object",
        properties: {
          goal_path: { type: "string", description: "Draft goal path from create_draft_goal / list_goals" },
          confidence_percentage: {
            type: "integer",
            minimum: 0,
            maximum: 100,
            description: "Optional: set current-week confidence while starting (also starts the goal)"
          },
          confidence_reason: { type: "string", description: "Optional notes / Learnings" },
          learnings: { type: "string", description: "Optional Learnings; same as confidence_reason if both sent" }
        },
        required: ["goal_path"],
        additionalProperties: false
      },
      "propose_goal_update" => {
        type: "object",
        properties: {
          goal_path: { type: "string", description: "Goal path to update" },
          title: { type: "string" },
          description: { type: "string" },
          goal_type: {
            type: "string",
            enum: %w[inspirational_objective qualitative_key_result quantitative_key_result progressive_outcome stepping_stone_activity],
            description: "progressive_outcome conversion is draft-only"
          },
          privacy_level: { type: "string" },
          most_likely_target_date: { type: "string" },
          earliest_target_date: { type: "string" },
          latest_target_date: { type: "string" },
          initial_confidence: { type: "string", enum: %w[commit stretch transform] },
          owner_path: { type: "string", description: "New owner path" },
          owner_type: {
            type: "string",
            enum: %w[CompanyTeammate Organization Department Team Company]
          },
          owner_id: { type: "integer" },
          add_parent_paths: {
            type: "array",
            items: { type: "string" },
            description: "Parent goal paths to link"
          },
          remove_parent_paths: {
            type: "array",
            items: { type: "string" },
            description: "Parent goal paths to unlink"
          },
          outcome_baseline: {
            type: "string",
            description: "Draft-only Progressive Outcome baseline number"
          },
          outcome_commit: {
            type: "string",
            description: "Draft-only Progressive Outcome Commit target"
          },
          outcome_stretch: {
            type: "string",
            description: "Draft-only Progressive Outcome Stretch target"
          },
          outcome_transform: {
            type: "string",
            description: "Draft-only Progressive Outcome Transform target"
          },
          outcome_unit: {
            type: "string",
            description: "Draft-only Progressive Outcome unit (e.g. %, pp)"
          },
          progressive_current_aim: {
            type: "string",
            enum: %w[commit stretch transform],
            description: "Draft-only current Progressive Outcome aim"
          }
        },
        required: ["goal_path"],
        additionalProperties: false
      },
      "confirm_goal_change" => {
        type: "object",
        properties: {
          change_token: {
            type: "string",
            description: "Token from propose_goal_update or set_current_week_goal_confidence (MCP). Applies the previewed change."
          }
        },
        required: ["change_token"],
        additionalProperties: false
      },
      "set_current_week_goal_confidence" => {
        type: "object",
        properties: {
          goal_path: { type: "string", description: "Goal path from tool results" },
          confidence_percentage: {
            type: "integer",
            minimum: 0,
            maximum: 100,
            description: "Confidence 0–100 for the current Monday week"
          },
          confidence_reason: { type: "string", description: "Optional notes / Learnings (encouraged when completing at 0 or 100)" },
          learnings: {
            type: "string",
            description: "Optional Learnings when completing (0 or 100); same as confidence_reason if both sent"
          }
        },
        required: ["goal_path", "confidence_percentage"],
        additionalProperties: false
      },
      "create_seat_suggestion_bundle" => {
        type: "object",
        properties: {
          bundle: {
            type: "object",
            description: "Seat suggestion proposal bundle (seat + title/team/position/assignments/abilities). See tool description."
          }
        },
        required: ["bundle"],
        additionalProperties: false
      },
      "create_assignment_suggestion_bundle" => {
        type: "object",
        properties: {
          bundle: {
            type: "object",
            description: "Assignment suggestion bundle (assignments[] with nested abilities[]). Drafts only."
          }
        },
        required: ["bundle"],
        additionalProperties: false
      },
      "create_ability_suggestion_bundle" => {
        type: "object",
        properties: {
          bundle: {
            type: "object",
            description: "Ability suggestion bundle (abilities[] create/edit drafts). Drafts only."
          }
        },
        required: ["bundle"],
        additionalProperties: false
      },
      "mint_feedback_link" => {
        type: "object",
        properties: {
          observed: {
            type: "object",
            description: "Doer / subject of feedback. Provide teammate_id and/or email and/or phone.",
            properties: {
              teammate_id: { type: "integer" },
              email: { type: "string" },
              phone: { type: "string" }
            },
            additionalProperties: false
          },
          observer: {
            type: "object",
            description: "Requestor who will answer. teammate_id / person_id / email / phone. Creates a Person stub if only email/phone and no match.",
            properties: {
              teammate_id: { type: "integer" },
              person_id: { type: "integer" },
              email: { type: "string" },
              phone: { type: "string" }
            },
            additionalProperties: false
          },
          topics: {
            description: "Offer key (values|assignment:ID|ability:ID), subject_line string, topic strings, or {objects:[{object_type,object_id}]} / {offer_key:} / {topics:[]}."
          },
          feedback_request_id: {
            type: "integer",
            description: "Reuse an existing FR id in this org (skips topic find/create)."
          },
          observed_teammate_id: { type: "integer", description: "Flat alias for observed.teammate_id" },
          observed_email: { type: "string" },
          observed_phone: { type: "string" },
          observer_person_id: { type: "integer" },
          observer_teammate_id: { type: "integer" },
          observer_email: { type: "string" },
          observer_phone: { type: "string" }
        },
        additionalProperties: false
      }
    }.freeze

    DESCRIPTIONS = {
      "list_teammates" => "List teammates in the organization (directory). Prefer paths from results over numeric ids. Rows may include grow_by_abilities_path, calibration_path, has_earned_milestones, can_award_milestone, and award_milestone_blocked_reason when the caller can see those pages. For how to award a milestone, call list_milestone_award_destinations(query) with the user's question. Ranking: if no employee is named, explain and ask who; if the named employee has no earned milestones yet, send them to calibration_path first; if employee and ability are both named, link teammate_ability_path first, then grow_by_abilities_path; if only the employee is named, link grow_by_abilities_path; mention Bulk award milestones last as a manager override. If can_award_milestone is false, still explain the path and say the asker cannot award that person. Do not invent Grow by Abilities, calibration, or teammate+ability paths. Paginate with limit (1–50) + offset; response includes total_count, has_more, next_offset.",
      "list_milestone_award_destinations" => "Read-only award destinations for a required query (the award question or employee/ability names). Always returns ranking. Destinations stay empty when no employee is named, so ask who. When names match, each destination includes grow_by_abilities_path, calibration_path, has_earned_milestones, can_award_milestone, award_milestone_blocked_reason, and abilities[] with teammate_ability_path. Ranking: if no employee is named, explain and ask who; if the named employee has no earned milestones yet, send them to calibration_path first; if employee and ability are both named, link teammate_ability_path first, then grow_by_abilities_path; if only the employee is named, link grow_by_abilities_path; mention Bulk award milestones last as a manager override. If can_award_milestone is false, still explain the path and say the asker cannot award that person. Do not invent Grow by Abilities, calibration, or teammate+ability paths.",
      "list_goals" => "List goals visible to you. Each goal includes owned_by_me, created_by_me, owner (type/name/path), and creator. Optional filters AND together; omit filters for the full labeled list. Paginate with limit + offset (total_count, has_more, next_offset).",
      "list_assignments" => "List non-archived assignments. Default detail=expensive includes tagline, handbook_documents (title/path/kind), and outcome description strings (handbook/required_activities blobs are nil/hidden); pass detail=minimal (title+path only) to save tokens. Filter with ability_path for reverse lookup (adds ability_milestone_level). Paginate with limit + offset (total_count, has_more, next_offset). Compact reverse summary also on get_ability.",
      "list_abilities" => "List non-archived abilities. Default detail=expensive includes description and milestone_1–5_description (null when empty); pass detail=minimal (name+path only) to save tokens. Paginate with limit + offset (total_count, has_more, next_offset).",
      "list_positions" => "List non-archived positions (Assignment carriers). Expensive detail includes required/suggested Assignments with energy %. Pass detail=minimal to save tokens. Titles do not carry Assignments — use positions. Optional title_path filters to level variants. Filter with assignment_path for reverse lookup; assignment_link=required|suggested|all (default required). Paginate with limit + offset. Compact reverse summary also on get_assignment.",
      "get_position" => "Get one position by path (preferred). Includes Assignments with energy, each Assignment's ability table (milestone_level + ability path/name only), and required_abilities rollup (direct PositionAbility ∪ required Assignment abilities, with sources). Milestone prose: use get_ability. Titles do not carry Assignments.",
      "get_assignment" => "Get one assignment by path (preferred). Includes tagline, outcomes, linked Playbook/Handbook handbook_documents (with markdown), AssignmentAbility rows (milestone_level + path/name only), and compact positions[] reverse lookup (type + energy). handbook/required_activities blobs are hidden. For paginated browse of holding positions: list_positions(assignment_path=..., assignment_link=...). Milestone prose: use get_ability.",
      "get_ability" => "Get one ability by path (preferred). Full body including description and milestone_1–5_description, plus compact reverse assignments[] (with milestone_level) and positions[] that require it (direct ∪ required Assignments, with sources). For paginated assignment browse: list_assignments(ability_path=...). Awarding this ability to a person: call list_milestone_award_destinations(query) with the employee and ability names; do not invent a teammate+ability path from this catalog page.",
      "list_titles" => "List non-archived titles. Titles are NOT Assignment carriers — use list_positions/get_position for Assignments. Includes end_cap, path_clarity (clear if end_cap or has outbound TitlePath; inbound-only is missing), department, and (expensive) child positions + path edges. Pass detail=minimal to save tokens. Filter with department_path. Paginate with limit + offset.",
      "get_title" => "Get one title by path (preferred). Includes end_cap, path_clarity, department, child positions (level variants), and TitlePath edges. Titles do not carry Assignments.",
      "list_sitemap" => "List pages you can access in this organization (sections, labels, paths, page goals, also-known-as synonyms). Use for navigation / where-to-go questions. Bulk award milestones is a manager override for many milestones; awarding one person starts from calibration / Grow by Abilities / the teammate ability page via list_milestone_award_destinations.",
      "list_clarity_documents" => "List Clarity Library documents you can see. Thin rows (title, kind, owner, albums, path, source fields). Optional filters AND together: query, kind, album_path, owner_path, linked_path. Published content only. Paginate with limit + offset.",
      "get_clarity_document" => "Get one Clarity document by path. Returns published markdown, BlockNote blocks with ids, ACL, albums, links, and source fields. If you have a dirty draft, includes that draft only. Never returns another person's draft.",
      "find_clarity_document_matches" => "Find possible duplicate Clarity documents before create. Searches published content and your own dirty draft. Viewable matches may include title/path/snippet. A hidden source match warns that the source is claimed and never returns title, path, or content. Call this before create_draft_clarity_document.",
      "list_clarity_albums" => "List the Clarity album tree you can see. Album names and paths are visible to org teammates. Document counts split viewable vs restricted. Never returns titles of documents you cannot see.",
      "get_clarity_album" => "Get one Clarity album by path, including child albums and viewable documents. Restricted documents contribute a count only.",
      "list_observations" => "List published observations (OGOs) visible to you. Thin rows (story_preview + path). Optional filters AND together: timeframe (+ dates for between), rateable_path (Ability/Assignment/Aspiration), observation_type, story query. Hydrate one OGO with get_observation. Paginate with limit + offset (total_count, has_more, next_offset).",
      "get_observation" => "Get one observation (OGO) by path (preferred). Fully hydrated: full story, observer + observees (name/path), feelings, type/privacy/publish, goal, and ratings (rateable_type/id/name/path + rating + rating_label). Use after list_observations for analysis.",
      "search_organization" => "Search people, teams, departments, assignments, abilities, titles, positions, values, Clarity docs, and observations in the org. Title hits are NOT Assignment carriers (carries_assignments: false) — use positions for Assignments. Assignment/ability hits respect detail (default expensive full body fields; pass minimal to save tokens). Clarity hits are published docs you can see. People hits may include grow_by_abilities_path, calibration_path, has_earned_milestones, can_award_milestone, and award_milestone_blocked_reason. For how to award a milestone, call list_milestone_award_destinations(query); do not invent teammate+ability paths from a person hit plus an ability hit.",
      "create_draft_observation" => "Create a draft OGO only (never publishes). Use observee_path from other tools.",
      "create_draft_clarity_document" => "Create a live Clarity document owned by you (or an allowed owner). Viewer is locked to owner-only. Optional BlockNote blocks are saved on your draft and are not published. Optional source_system/source_id/source_url. If an unarchived doc already has that source and you can see it, returns that path with reused true and leaves content unchanged. If the source is claimed by a doc you cannot see, returns source_claimed with no title or path. Optional album_paths file the new doc. Never publishes and never widens published ACL. Call find_clarity_document_matches first.",
      "update_clarity_document_draft" => "Autosave your private draft for a Clarity document you can see. May change title, kind, owner, viewer, and BlockNote blocks. Never publishes. Keep existing block ids.",
      "add_clarity_document_link" => "Add a link between a Clarity document and an object you can both see. Never removes links.",
      "create_clarity_album" => "Create a Clarity album. Optional parent_album_path. Active album names are unique under the same parent, ignoring case. Duplicate names error; list albums first.",
      "file_clarity_document" => "File or unfile one Clarity document in one album. Requires the same publish permission as the app. filed=false unfiles.",
      "archive_clarity_document" => "Soft-archive or unarchive one Clarity document. Requires the same archive/update permission as the app (owner editor or Clarity Library admin). archived=true archives; archived=false unarchives. Soft-archive only (not destroy). Archived docs disappear from list_clarity_documents / get_clarity_document until unarchived. Pass archived explicitly (no default).",
      "create_draft_goal" => "Create a draft goal (not started). Owner required via owner_path. Optional parent_goal_paths (0..n). For OG3 Progressive Outcome (goal_type progressive_outcome), put C/S/T in the title (e.g. from 50% to [60|70|80]%) and optionally progressive_create_mode=expand_now. Call start_goal to activate. Prefer paths over ids.",
      "start_goal" => "Start a draft goal (sets started_at). Optional confidence_percentage sets current-week check-in while starting.",
      "propose_goal_update" => "Preview a goal field and/or parent-link update. Does not persist. Apply with confirm_goal_change(change_token). Progressive Outcome structured fields (outcome_*, progressive_current_aim) and converting to progressive_outcome are draft-only; sets the manual outcome-field lock.",
      "confirm_goal_change" => "Apply a pending goal mutation from propose_goal_update, advance_progressive_aim, or set_current_week_goal_confidence (MCP). Requires change_token from the preview response.",
      "advance_progressive_aim" => "Hit the current OG3 Progressive Outcome aim and create the next linked aim (Commit→Stretch→Transform). On MCP: preview + change_token; confirm_goal_change applies.",
      "set_current_week_goal_confidence" => "Set goal confidence for the current Monday week only. On MCP: returns change_token preview — call confirm_goal_change to apply. 0% or 100% completes the goal; Learnings optional.",
      "create_seat_suggestion_bundle" => "After summarizing a Seat suggestion, create draft Seat + linked Title/Team/Position/Assignment/Ability proposals. Never apply them.",
      "create_assignment_suggestion_bundle" => "After summarizing Assignment focus work, create draft Assignment (+ nested Ability) proposals. Never apply them.",
      "create_ability_suggestion_bundle" => "After summarizing Abilities focus work, create one or more draft Ability proposals. Never apply them.",
      "mint_feedback_link" => "Find or create a Feedback Request for observer→observed + topics and return answer_url / public_answer_url. External observers get a public /f/:token link; org teammates get the org answer path. Reuses /internal system-offer find-or-create. Does not send notifications."
    }.freeze

    TITLES = {
      "list_teammates" => "List teammates",
      "list_milestone_award_destinations" => "List milestone award destinations",
      "list_goals" => "List goals",
      "list_assignments" => "List assignments",
      "list_abilities" => "List abilities",
      "list_positions" => "List positions",
      "get_position" => "Get position",
      "get_assignment" => "Get assignment",
      "get_ability" => "Get ability",
      "list_titles" => "List titles",
      "get_title" => "Get title",
      "list_sitemap" => "List sitemap",
      "list_clarity_documents" => "List Clarity documents",
      "get_clarity_document" => "Get Clarity document",
      "find_clarity_document_matches" => "Find Clarity document matches",
      "list_clarity_albums" => "List Clarity albums",
      "get_clarity_album" => "Get Clarity album",
      "list_observations" => "List observations",
      "get_observation" => "Get observation",
      "search_organization" => "Search organization",
      "create_draft_observation" => "Create draft observation",
      "create_draft_clarity_document" => "Create Clarity document",
      "update_clarity_document_draft" => "Update Clarity document draft",
      "add_clarity_document_link" => "Add Clarity document link",
      "create_clarity_album" => "Create Clarity album",
      "file_clarity_document" => "File Clarity document",
      "archive_clarity_document" => "Archive Clarity document",
      "create_draft_goal" => "Create draft goal",
      "start_goal" => "Start goal",
      "propose_goal_update" => "Propose goal update",
      "confirm_goal_change" => "Confirm goal change",
      "advance_progressive_aim" => "Advance progressive aim",
      "set_current_week_goal_confidence" => "Set current-week goal confidence",
      "create_seat_suggestion_bundle" => "Create seat suggestion proposal bundle",
      "create_assignment_suggestion_bundle" => "Create assignment suggestion proposal bundle",
      "create_ability_suggestion_bundle" => "Create ability suggestion proposal bundle",
      "mint_feedback_link" => "Mint feedback request link"
    }.freeze

    module_function

    def tool_names
      TOOLS.keys
    end

    def write_tool?(name)
      WRITE_TOOLS.include?(name.to_s)
    end

    def read_tool_names
      tool_names - WRITE_TOOLS
    end

    def fetch(name)
      class_name = TOOLS[name.to_s]
      raise ::AgentTools::UnknownTool, "Unknown AgentTool: #{name.inspect}" if class_name.blank?

      class_name.constantize
    end

    def invoke(name, context:, **args)
      fetch(name).call(context: context, **args)
    end

    def description_for(name)
      DESCRIPTIONS[name.to_s]
    end

    def title_for(name)
      TITLES[name.to_s]
    end

    def input_schema_for(name)
      INPUT_SCHEMAS[name.to_s]
    end

    # Compact schemas for LLM proposal prompts (not MCP wire format).
    def write_tool_schemas
      {
        "create_draft_observation" => {
          "args" => {
            "observee_path" => "string path from tool context (required), e.g. /organizations/.../company_teammates/.../internal",
            "story" => "string (optional draft story)",
            "observation_type" => "kudos|feedback|quick_note (default feedback)",
            "privacy_level" => "optional privacy enum (default observed_and_managers)",
            "goal_path" => "optional goal path from tool context"
          },
          "effect" => "Creates a draft OGO (published_at nil). Never publishes. Use paths, never numeric ids."
        },
        "create_draft_clarity_document" => {
          "args" => {
            "title" => "string (required)",
            "kind" => "optional document kind; default how_to",
            "owner_path" => "optional owner path; default current teammate",
            "blocks" => "optional BlockNote JSON array; saved on the caller's draft, not published",
            "link_path" => "optional object path to link after create",
            "source_system" => "optional source system",
            "source_id" => "optional source id",
            "source_url" => "optional source URL",
            "album_paths" => "optional album paths to file the new doc"
          },
          "effect" => "Creates a live owner-only Clarity doc. Viewer cannot be set on create. Body edits stay on the caller's draft. Reuses a viewable unarchived source match. Never publishes."
        },
        "update_clarity_document_draft" => {
          "args" => {
            "path" => "Clarity document path from tool context (required)",
            "title" => "optional draft title",
            "kind" => "optional draft kind",
            "owner_path" => "optional draft owner path",
            "viewer_key" => "optional draft viewer key; does not publish",
            "blocks" => "optional full BlockNote JSON array with existing ids preserved"
          },
          "effect" => "Autosaves the caller's private draft. Never publishes and never changes published blocks."
        },
        "add_clarity_document_link" => {
          "args" => {
            "path" => "Clarity document path from tool context (required)",
            "link_path" => "object path from tool context (required)"
          },
          "effect" => "Adds a link when the caller can see both the document and the object. Never unlinks."
        },
        "set_current_week_goal_confidence" => {
          "args" => {
            "goal_path" => "string path from tool context (required) — active (not completed/deleted) goal only",
            "confidence_percentage" => "integer 0-100 (required); 0 or 100 completes the goal",
            "confidence_reason" => "string (optional notes / Learnings; encouraged when completing)",
            "learnings" => "string (optional Learnings when completing; same as confidence_reason)"
          },
          "effect" => "Upserts confidence for the current Monday week only (Ask OG host-confirmed). Rejects completed/deleted goals. Completing (0%/100%) does not require Learnings; late vs on-time is inferred from dates."
        },
        "create_seat_suggestion_bundle" => {
          "args" => {
            "bundle" => {
              "seat" => {
                "why_needed" => "string",
                "why_now" => "string",
                "costs_risks" => "string",
                "job_classification" => "Salaried Exempt|Salaried Non-Exempt|Hourly|Contractor|Intern",
                "seat_needed_by" => "YYYY-MM-DD optional",
                "reports" => "string optional"
              },
              "title" => {
                "mode" => "create|existing",
                "path" => "existing title path when mode=existing",
                "external_title" => "string when mode=create",
                "position_summary" => "string optional"
              },
              "team" => {
                "mode" => "create|existing|none",
                "name" => "string when mode=create",
                "team_id" => "integer optional when mode=existing"
              },
              "position" => {
                "position_summary" => "string optional",
                "position_level_hint" => "usually 1"
              },
              "assignments" => [
                {
                  "mode" => "create|edit|existing",
                  "path" => "existing assignment path",
                  "title" => "title-like role noun (e.g. Campaign Manager, Demo Sourcer, Pipeline Driver — not Execution/Development/Handoff phrases)",
                  "tagline" => "string",
                  "energy_percentage" => "integer",
                  "assignment_type" => "required|suggested",
                  "outcomes" => ["**(Summary)** specific measurable/observable outcome with thresholds"],
                  "required_activities" => "recurring/cadence work (daily/weekly/etc. lives here, not in Seat defense)",
                  "handbook" => "how to do the Assignment well (process/standards)",
                  "abilities" => [
                    {
                      "mode" => "create|edit|existing",
                      "path" => "existing ability path",
                      "name" => "tierable/demonstrable capability noun",
                      "description" => "short capability definition only (1–2 sentences; not milestone prose)",
                      "milestone_level" => "1-5 required level on the Assignment",
                      "milestone_1_examples" => "I early proof (~test/quarter); replaces Milestone I Examples block",
                      "milestone_2_examples" => "II early proof without hand-holding; replaces Milestone II Examples block",
                      "milestone_3_examples" => "III sustained org impact (~year); replaces Milestone III Examples block",
                      "milestone_4_examples" => "IV company-wide sustained impact; replaces Milestone IV Examples block",
                      "milestone_5_examples" => "V rare industry/community recognition; replaces Milestone V Examples block",
                      "milestone_examples" => {
                        "1" => "optional nested form of milestone_1_examples",
                        "2" => "optional nested form of milestone_2_examples",
                        "3" => "optional nested form of milestone_3_examples",
                        "4" => "optional nested form of milestone_4_examples",
                        "5" => "optional nested form of milestone_5_examples"
                      }
                    }
                  ]
                }
              ]
            }
          },
          "effect" => "Creates draft proposals only (Seat collective + children). Does not apply. Prefer reuse via existing/edit paths from tool context. Cadence/work-shape content belongs in Assignment outcomes/required_activities/handbook only."
        },
        "create_assignment_suggestion_bundle" => {
          "args" => {
            "bundle" => {
              "assignments" => [
                {
                  "mode" => "create|edit|existing",
                  "path" => "existing assignment path",
                  "title" => "string",
                  "tagline" => "string",
                  "outcomes" => ["string or outcome hash"],
                  "required_activities" => "string",
                  "handbook" => "string",
                  "abilities" => [
                    {
                      "mode" => "create|edit|existing",
                      "path" => "existing ability path",
                      "name" => "string",
                      "description" => "string",
                      "milestone_level" => "1-5"
                    }
                  ]
                }
              ]
            }
          },
          "effect" => "Creates draft Assignment (+ Ability) proposals only. Does not apply."
        },
        "create_ability_suggestion_bundle" => {
          "args" => {
            "bundle" => {
              "abilities" => [
                {
                  "mode" => "create|edit|existing",
                  "path" => "existing ability path",
                  "name" => "string",
                  "description" => "string",
                  "milestone_1_description" => "string optional",
                  "milestone_2_description" => "string optional",
                  "milestone_3_description" => "string optional",
                  "milestone_4_description" => "string optional",
                  "milestone_5_description" => "string optional"
                }
              ]
            }
          },
          "effect" => "Creates draft Ability proposals only. Does not apply."
        }
      }
    end
  end
end
