# frozen_string_literal: true

module AgentTools
  # Shared assignment / ability / position / title serialization for AgentTools.
  module MaapSerializers
    TITLE_NOT_ASSIGNMENT_CARRIER =
      "Titles do not carry Assignments. Positions do — use list_positions / get_position " \
      "(or get_title child positions)."

    module_function

    def assignment(context, assignment, detail: Detail::DEFAULT, handbook_document_body: false)
      base = {
        title: assignment.title,
        path: RecordPaths.assignment_path(context, assignment)
      }
      return base unless Detail.expensive?(detail)

      handbook_docs = viewable_handbook_clarity_documents(context, assignment)
      handbook_blob = handbook_docs.any? ? nil : assignment.handbook

      base.merge(
        tagline: assignment.tagline,
        required_activities: assignment.required_activities,
        handbook: handbook_blob,
        handbook_documents: handbook_docs.map { |document|
          handbook_clarity_document_row(context, document, include_body: handbook_document_body)
        },
        outcomes: assignment.assignment_outcomes.ordered.filter_map { |o| o.description.presence }
      )
    end

    def viewable_handbook_clarity_documents(context, assignment)
      teammate = context.company_teammate
      docs = assignment.handbook_clarity_documents
      docs = docs.includes(:blocks) if docs.respond_to?(:includes)
      Array(docs).select { |document| document.viewable_by?(teammate) }
    end

    def handbook_clarity_document_row(context, document, include_body: false)
      row = {
        title: document.title,
        kind: document.kind,
        kind_label: Document.kind_label(document.kind),
        path: RecordPaths.clarity_document_path(context, document)
      }
      return row unless include_body

      row.merge(markdown: document.to_markdown)
    end

    def ability(context, ability, detail: Detail::DEFAULT)
      base = {
        name: ability.name,
        path: RecordPaths.ability_path(context, ability)
      }
      return base unless Detail.expensive?(detail)

      base.merge(
        description: ability.description,
        milestone_1_description: ability.milestone_1_description.presence,
        milestone_2_description: ability.milestone_2_description.presence,
        milestone_3_description: ability.milestone_3_description.presence,
        milestone_4_description: ability.milestone_4_description.presence,
        milestone_5_description: ability.milestone_5_description.presence
      )
    end

    def position_assignment_link(context, position_assignment, include_abilities: false)
      assignment = position_assignment.assignment
      base = {
        title: assignment&.title,
        path: assignment ? RecordPaths.assignment_path(context, assignment) : nil,
        assignment_type: position_assignment.assignment_type,
        min_estimated_energy: position_assignment.min_estimated_energy,
        max_estimated_energy: position_assignment.max_estimated_energy,
        anticipated_energy_percentage: position_assignment.anticipated_energy_percentage,
        energy_range_display: position_assignment.energy_range_display
      }
      return base unless include_abilities && assignment

      base.merge(abilities: assignment_ability_links(context, assignment))
    end

    def assignment_ability_links(context, assignment)
      assignment.assignment_abilities.includes(:ability).by_milestone_level.filter_map do |aa|
        next unless aa.ability

        ability_milestone_link(context, aa.ability, aa.milestone_level)
      end
    end

    def ability_milestone_link(context, ability, milestone_level)
      {
        name: ability.name,
        path: RecordPaths.ability_path(context, ability),
        milestone_level: milestone_level.to_i
      }
    end

    # Position rollup: direct PositionAbility ∪ abilities on required Assignments (My Growth truth).
    def position_required_abilities(context, position)
      requirements = MyGrowthAbilityMilestoneRows.structured_requirements_by_ability_id(position)
      return [] if requirements.empty?

      abilities = Ability.where(id: requirements.keys).index_by(&:id)
      requirements.filter_map do |ability_id, data|
        ability = abilities[ability_id]
        next unless ability

        {
          name: ability.name,
          path: RecordPaths.ability_path(context, ability),
          minimum_milestone_level: data[:minimum_milestone_level],
          sources: data[:sources].map { |source| ability_requirement_source(context, source) }
        }
      end.sort_by { |row| row[:name].to_s.downcase }
    end

    def ability_requirement_source(context, source)
      assignment = source[:assignment]
      {
        kind: source[:kind].to_s,
        milestone_level: source[:level].to_i,
        assignment_title: assignment&.title,
        assignment_path: assignment ? RecordPaths.assignment_path(context, assignment) : nil
      }
    end

    # Reverse: positions that link this assignment (compact).
    def assignment_positions(context, assignment)
      pas = assignment.position_assignments
        .includes(position: [:position_level, :title])
        .select { |pa| pa.position && !pa.position.archived? }
        .sort_by { |pa|
          [pa.position.display_name.to_s.downcase, pa.assignment_type.to_s]
        }

      pas.map { |pa|
        position = pa.position
        {
          display_name: position.display_name,
          path: RecordPaths.position_path(context, position),
          level: position.position_level&.level,
          assignment_type: pa.assignment_type,
          min_estimated_energy: pa.min_estimated_energy,
          max_estimated_energy: pa.max_estimated_energy,
          anticipated_energy_percentage: pa.anticipated_energy_percentage,
          energy_range_display: pa.energy_range_display
        }
      }
    end

    # Reverse: assignments that require this ability (compact).
    def ability_assignments(context, ability)
      ability.assignment_abilities.includes(:assignment).filter_map do |aa|
        assignment = aa.assignment
        next if assignment.nil? || assignment.archived?

        {
          title: assignment.title,
          path: RecordPaths.assignment_path(context, assignment),
          milestone_level: aa.milestone_level.to_i
        }
      end.sort_by { |row| row[:title].to_s.downcase }
    end

    # Reverse: positions that require this ability via direct PositionAbility or required Assignments.
    def ability_requiring_positions(context, ability)
      grouped = Hash.new { |h, k| h[k] = { levels: [], sources: [] } }

      PositionAbility.where(ability_id: ability.id)
        .includes(position: [:position_level, :title])
        .find_each do |pa|
          position = pa.position
          next if position.nil? || position.archived?

          level = pa.milestone_level.to_i
          grouped[position.id][:position] ||= position
          grouped[position.id][:levels] << level
          grouped[position.id][:sources] << { kind: :direct, level: level, assignment: nil }
        end

      aa_by_assignment_id = ability.assignment_abilities.index_by(&:assignment_id)
      if aa_by_assignment_id.any?
        PositionAssignment.required
          .where(assignment_id: aa_by_assignment_id.keys)
          .includes(:assignment, position: [:position_level, :title])
          .find_each do |pa|
            position = pa.position
            next if position.nil? || position.archived?

            aa = aa_by_assignment_id[pa.assignment_id]
            next unless aa

            level = aa.milestone_level.to_i
            grouped[position.id][:position] ||= position
            grouped[position.id][:levels] << level
            grouped[position.id][:sources] << {
              kind: :assignment,
              level: level,
              assignment: pa.assignment
            }
          end
      end

      grouped.values.filter_map do |data|
        position = data[:position]
        next unless position

        {
          display_name: position.display_name,
          path: RecordPaths.position_path(context, position),
          level: position.position_level&.level,
          minimum_milestone_level: data[:levels].max,
          sources: data[:sources].map { |source| ability_requirement_source(context, source) }
        }
      end.sort_by { |row| row[:display_name].to_s.downcase }
    end

    def position(context, position, detail: Detail::DEFAULT, include_assignments: nil, include_ability_requirements: false)
      include_assignments = Detail.expensive?(detail) if include_assignments.nil?
      title = position.title
      base = {
        display_name: position.display_name,
        path: RecordPaths.position_path(context, position),
        level: position.position_level&.level,
        title: {
          title: title&.external_title,
          path: title ? RecordPaths.title_path(context, title) : nil,
          carries_assignments: false
        }
      }
      return base unless include_assignments

      pas =
        if include_ability_requirements
          position.position_assignments
            .includes(assignment: { assignment_abilities: :ability })
            .ordered_by_max_energy_then_title
        else
          position.position_assignments.includes(:assignment).ordered_by_max_energy_then_title
        end

      payload = base.merge(
        assignments: pas.map { |pa|
          position_assignment_link(context, pa, include_abilities: include_ability_requirements)
        }
      )
      return payload unless include_ability_requirements

      payload.merge(
        required_abilities: position_required_abilities(context, position),
        required_abilities_note:
          "Union of direct PositionAbility rows and abilities on required Assignments only. " \
          "Milestone prose: use get_ability."
      )
    end

    def title_summary(context, title)
      {
        title: title.external_title,
        path: RecordPaths.title_path(context, title),
        carries_assignments: false,
        note: TITLE_NOT_ASSIGNMENT_CARRIER
      }
    end

    def title(context, title, detail: Detail::DEFAULT)
      outbound = title.outbound_title_paths.to_a
      path_clarity, path_clarity_reason = title_path_clarity(title, outbound)

      base = title_summary(context, title).merge(
        end_cap: title.end_cap?,
        path_clarity: path_clarity,
        path_clarity_reason: path_clarity_reason,
        major_level: title.position_major_level&.major_level,
        department: department_ref(context, title.department)
      )
      return base unless Detail.expensive?(detail)

      positions = title.positions.unarchived.includes(:position_level).sort_by { |p|
        level_tuple(p)
      }
      inbound = title.inbound_title_paths.includes(:from_title).to_a
      outbound_loaded = title.outbound_title_paths.includes(:to_title).to_a

      base.merge(
        positions: positions.map { |p|
          {
            display_name: p.display_name,
            path: RecordPaths.position_path(context, p),
            level: p.position_level&.level
          }
        },
        inbound_paths: inbound.map { |path| title_path_edge(context, path, direction: :inbound) },
        outbound_paths: outbound_loaded.map { |path| title_path_edge(context, path, direction: :outbound) }
      )
    end

    def title_path_clarity(title, outbound = nil)
      outbound ||= title.outbound_title_paths
      if title.end_cap?
        [true, "end_cap"]
      elsif outbound.any?
        [true, "has_outbound"]
      else
        [false, "missing"]
      end
    end

    def title_path_edge(context, path, direction:)
      neighbor = direction == :inbound ? path.from_title : path.to_title
      {
        path_type: path.path_type,
        path_type_label: path.path_type_label,
        title: neighbor&.external_title,
        path: neighbor ? RecordPaths.title_path(context, neighbor) : nil
      }
    end

    def department_ref(context, department)
      return nil if department.nil?

      {
        name: department.name,
        path: RecordPaths.department_path(context, department)
      }
    end

    def level_tuple(position)
      level_str = position.position_level&.level
      major, minor = level_str.to_s.split(".", 2).map(&:to_i)
      [major.to_i, minor.to_i]
    end
  end
end
