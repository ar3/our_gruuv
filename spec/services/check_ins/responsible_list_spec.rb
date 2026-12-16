# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckIns::ResponsibleList do
  let(:organization) { create(:organization, :company) }
  let(:manager_person) { create(:person) }
  let(:employee_person) { create(:person) }
  let(:manager) { create(:teammate, :assigned_employee, person: manager_person, organization: organization) }
  let(:employee) { create(:teammate, :assigned_employee, person: employee_person, organization: organization) }

  before do
    create(:employment_tenure, teammate: manager, company: organization, started_at: 1.year.ago, ended_at: nil)
    create(:employment_tenure, teammate: employee, company: organization, manager: manager, started_at: 1.year.ago, ended_at: nil)
  end

  def call_list(**overrides)
    described_class.call(
      organization: organization,
      viewer_teammate: manager,
      viewer_person: manager_person,
      **overrides
    )
  end

  it "includes the viewer's required items and a direct report's required items" do
    result = call_list(health: "all")
    teammate_ids = result[:rows].map { |row| row[:teammate].id }.uniq

    expect(teammate_ids).to include(manager.id, employee.id)
    expect(result[:rows].map { |row| row[:role] }.uniq).to include(:employee, :manager)
    expect(result[:spotlight_stats][:total]).to eq(result[:rows].size)
  end

  it "defaults the table to Warning and Needs Attention" do
    result = call_list

    expect(result[:health]).to eq("needs_work")
    expect(result[:filtered_rows]).to all(satisfy { |row| %w[warning needs_attention].include?(row[:status]) })
  end

  it "sorts Needs Attention ahead of healthier items" do
    result = call_list(health: "all")
    ranks = result[:rows].map { |row| EngagementHealth.status_severity_rank(row[:status]) }

    expect(ranks).to eq(ranks.sort)
  end

  it "filters by person and type" do
    result = call_list(health: "all", teammate_id: employee.id, kind: "position")

    expect(result[:filtered_rows]).to all(satisfy { |row| row[:teammate].id == employee.id && row[:type] == :position })
  end

  describe "next step copy" do
    let(:manager_person) { create(:person, first_name: "Morgan", last_name: "Lee", preferred_name: nil) }
    let(:employee_person) { create(:person, first_name: "Riley", last_name: "Chen", preferred_name: nil) }

    def position_row_for(result, teammate)
      result[:rows].find { |row| row[:teammate].id == teammate.id && row[:type] == :position }
    end

    it "starts with Start check-in when there is no open check-in" do
      row = position_row_for(call_list(health: "all"), manager)

      expect(row[:next_step]).to eq("Start check-in")
      expect(row[:your_side_complete]).to be(false)
    end

    it "names the manager when the employee side is done" do
      tenure = employee.employment_tenures.active.first
      create(:position_check_in, :employee_completed, teammate: employee, employment_tenure: tenure, manager_completed_at: nil)

      employee_view = described_class.call(
        organization: organization,
        viewer_teammate: employee,
        viewer_person: employee_person,
        health: "all"
      )
      manager_view = call_list(health: "all")

      employee_row = position_row_for(employee_view, employee)
      manager_row = position_row_for(manager_view, employee)

      expect(employee_row[:next_step]).to eq("Waiting on #{manager_person.display_name}")
      expect(employee_row[:your_side_complete]).to be(true)
      expect(manager_row[:next_step]).to eq("Complete as Manager")
      expect(manager_row[:your_side_complete]).to be(false)
    end

    it "names the employee when the manager side is done" do
      tenure = employee.employment_tenures.active.first
      create(
        :position_check_in,
        :manager_completed,
        teammate: employee,
        employment_tenure: tenure,
        employee_completed_at: nil,
        manager_completed_by_teammate: manager
      )

      employee_view = described_class.call(
        organization: organization,
        viewer_teammate: employee,
        viewer_person: employee_person,
        health: "all"
      )
      manager_view = call_list(health: "all")

      employee_row = position_row_for(employee_view, employee)
      manager_row = position_row_for(manager_view, employee)

      expect(employee_row[:next_step]).to eq("Complete as Employee")
      expect(employee_row[:your_side_complete]).to be(false)
      expect(manager_row[:next_step]).to eq("Waiting on #{employee_person.display_name}")
      expect(manager_row[:your_side_complete]).to be(true)
    end

    it "asks for joint review when both sides are done" do
      tenure = employee.employment_tenures.active.first
      create(
        :position_check_in,
        :ready_for_finalization,
        teammate: employee,
        employment_tenure: tenure,
        manager_completed_by_teammate: manager
      )

      employee_row = position_row_for(
        described_class.call(
          organization: organization,
          viewer_teammate: employee,
          viewer_person: employee_person,
          health: "all"
        ),
        employee
      )
      manager_row = position_row_for(call_list(health: "all"), employee)

      expect(employee_row[:next_step]).to eq("Ready for joint review")
      expect(employee_row[:your_side_complete]).to be(false)
      expect(manager_row[:next_step]).to eq("Ready for joint review")
      expect(manager_row[:your_side_complete]).to be(false)
    end
  end
end
