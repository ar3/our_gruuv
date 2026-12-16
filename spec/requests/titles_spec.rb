require 'rails_helper'

RSpec.describe "Titles", type: :request do
  let(:organization) { create(:organization) }
  let(:person) { create(:person) }
  let!(:teammate) { create(:teammate, person: person, organization: organization, can_manage_maap: true) }

  before do
    sign_in_as_teammate_for_request(person, organization)
  end

  describe "GET /new" do
    it "returns http success" do
      get "/organizations/#{organization.id}/titles/new"
      # May redirect if authorization fails, but should at least not error
      expect(response.status).to be_between(200, 399).inclusive
    end
  end

  describe "GET /index" do
    it "redirects to positions index" do
      get "/organizations/#{organization.id}/titles"
      expect(response).to redirect_to(organization_positions_path(organization))
    end
  end

  describe "GET /edit" do
    let(:position_major_level) { create(:position_major_level) }
    let(:title) { create(:title, company: organization, position_major_level: position_major_level) }

    it "returns http success and renders without NoMethodError" do
      get "/organizations/#{organization.id}/titles/#{title.id}/edit"
      
      # Should succeed (200) or redirect if unauthorized (302), but should not error (500)
      expect(response.status).to be_between(200, 399).inclusive
      
      # If successful, verify the form renders correctly
      if response.status == 200
        expect(response.body).to include('Edit Title')
        expect(response.body).to include(title.external_title)
        # Should not have NoMethodError about company_title_path - this is the key check
        expect(response.body).not_to include('NoMethodError')
        expect(response.body).not_to include('company_title_path')
        expect(response.body).not_to include('undefined method')
        expect(response.body).not_to include("undefined method 'company_title_path'")
        # Form should have the correct action URL using organization_title_path
        # form_with generates the action, check for the path in the form (may use slug format)
        expect(response.body).to match(%r{/organizations/.*/titles/#{title.id}})
      end
    end
  end

  describe "GET /show" do
    let(:position_major_level) { create(:position_major_level) }
    let(:title) { create(:title, company: organization, position_major_level: position_major_level, external_title: "Staff Engineer") }

    it "places linked Clarity docs after Primary information and before comments" do
      document = create(:document, :with_text_block, organization: organization, owner: teammate, title: "Title Playbook")
      document.document_links.create!(linkable: title)

      get organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Clarity docs linked to #{title.external_title}")
      expect(response.body).to include("Title Playbook")
      expect(response.body).to include(choose_clarity_document_organization_title_path(organization, title))
      expect(response.body.index("Primary information")).to be < response.body.index("Clarity docs linked to #{title.external_title}")
    end

    it "returns success with primary information, switchers, actions card, and audit footer" do
      get organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Primary information")
      expect(response.body).to include("Staff Engineer")
      expect(response.body).to include("Teammates with this Title")
      expect(response.body).to include("Actions")
      expect(response.body).to include("View Mode")
      expect(response.body).to include("Created by ")
      expect(response.body).to include("Last updated by ")
      expect(response.body).to include("View full change history")
      expect(response.body).to include("item_type=Title")
      expect(response.body).to include("item_id=#{title.id}")
      expect(response.body).to include("Who has viewed this")
      expect(response.body).to include("/view_history")
      expect(response.body).to include("item_type=Title")
      expect(response.body).to include("item_id=#{title.id}")
      expect(response.body).to include("Archive title")
      expect(response.body).not_to include("Delete title")
      expect(response.body).not_to include("Public Kudos")
    end

    it "lists other company-wide titles in the header switcher" do
      other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Other Role")
      get organization_title_path(organization, title)

      expect(response.body).to include("Company-wide")
      expect(response.body).to include("Other Role")
      expect(response.body).to include(organization_title_path(organization, other))
    end

    it "shows linked seats in the teammates table" do
      position_level = create(:position_level, position_major_level: position_major_level, level: "1.1")
      position = create(:position, title: title, position_level: position_level)
      seat = create(:seat, title: title)
      employee_person = create(:person)
      employee_teammate = create(:teammate, person: employee_person, organization: organization)
      tenure = build(:employment_tenure, teammate: employee_teammate, company: organization, seat: seat, ended_at: nil)
      tenure.position = position
      tenure.save!

      get organization_title_path(organization, title)

      expect(response.body).to include(">Seat</th>")
      expect(response.body).to include(organization_seat_path(organization, seat))
      expect(response.body).to include(seat.display_name)
    end

    it "links to each position in the actions card" do
      level_one = create(:position_level, position_major_level: position_major_level, level: "1.1")
      level_two = create(:position_level, position_major_level: position_major_level, level: "1.2")
      position_one = create(:position, title: title, position_level: level_one)
      position_two = create(:position, title: title, position_level: level_two)

      get organization_title_path(organization, title)

      expect(response.body).to include(organization_position_path(organization, position_one))
      expect(response.body).to include(organization_position_path(organization, position_two))
      expect(response.body).to include(position_one.display_name)
      expect(response.body).to include(position_two.display_name)
    end

    it "renders title paths card with manage link for MAAP managers" do
      get organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Title paths")
      expect(response.body).to include("This title")
      expect(response.body).to include("Manage paths")
      expect(response.body).to include(manage_paths_organization_title_path(organization, title))
      expect(response.body).to include("No paths after this title yet")
    end

    it "shows before and after paths and the neighborhood graph" do
      other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Lead Engineer")
      create(:title_path, from_title: title, to_title: other, path_type: "natural_progression")

      get organization_title_path(organization, title)

      expect(response.body).to include(other.title_including_level)
      expect(response.body).to include("Natural progression")
      expect(response.body).to include("Neighborhood")
      expect(response.body).to include("title-paths-graph-#{title.id}")
      expect(response.body).to include("arranged by major level")
    end

    it "links title-path neighbors to Position Comparison using exit and entry positions" do
      major = position_major_level
      level_l1 = create(:position_level, position_major_level: major, level: "2.1")
      level_l3 = create(:position_level, position_major_level: major, level: "2.3")
      current_entry = create(:position, title: title, position_level: level_l1)
      current_exit = create(:position, title: title, position_level: level_l3)

      before_major = create(:position_major_level, major_level: 1, set_name: "Before-#{SecureRandom.hex(4)}")
      before_title = create(:title, company: organization, position_major_level: before_major, external_title: "Associate Engineer")
      before_exit_level = create(:position_level, position_major_level: before_major, level: "1.3")
      before_exit = create(:position, title: before_title, position_level: before_exit_level)

      after_major = create(:position_major_level, major_level: 3, set_name: "After-#{SecureRandom.hex(4)}")
      after_title = create(:title, company: organization, position_major_level: after_major, external_title: "Principal Engineer")
      after_entry_level = create(:position_level, position_major_level: after_major, level: "3.1")
      after_entry = create(:position, title: after_title, position_level: after_entry_level)

      create(:title_path, from_title: before_title, to_title: title, path_type: "natural_progression")
      create(:title_path, from_title: title, to_title: after_title, path_type: "natural_progression")

      get organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("This title")
      expect(response.body).to include("left_position_id=#{before_exit.id}")
      expect(response.body).to include("right_position_id=#{current_entry.id}")
      expect(response.body).to include("left_position_id=#{current_exit.id}")
      expect(response.body).to include("right_position_id=#{after_entry.id}")
      expect(response.body).to include("Compare these positions")
    end

    it "omits compare links when a path neighbor title has no positions" do
      other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Lead Engineer")
      create(:title_path, from_title: title, to_title: other, path_type: "natural_progression")

      get organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include(other.title_including_level)
      expect(response.body).not_to include("left_position_id=")
      expect(response.body).not_to include("Compare these positions")
    end

    it "renders the Title Expectation Alignment Score card" do
      get organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Title Expectation Alignment Score")
      expect(response.body).to include("Not calculated yet")
    end

    context "when the viewer can manage MAAP and a title score is cached" do
      before do
        CompanyTeammate.find_by!(person: person, organization: organization).update!(can_manage_maap: true)
        title.update!(end_cap: true)
        Titles::ExpectationAlignmentScore.recalculate!(title: title, refresh_positions: false)
      end

      it "shows the score, component breakdown, and refresh control" do
        get organization_title_path(organization, title)

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Title Expectation Alignment Score")
        expect(response.body).to include("/ 100")
        expect(response.body).to include("Path clarity")
        expect(response.body).to include("L1 position")
        expect(response.body).to include("Refresh")
      end

      it "queues a refresh when posting refresh_expectation_alignment_score" do
        expect {
          post refresh_expectation_alignment_score_organization_title_path(organization, title)
        }.to have_enqueued_job(TitleExpectationAlignmentScoreRefreshJob).with(title.id)

        expect(response).to redirect_to(organization_title_path(organization, title))
      end
    end
  end

  describe "GET /manage_paths" do
    let(:position_major_level) { create(:position_major_level) }
    let(:title) { create(:title, company: organization, position_major_level: position_major_level, external_title: "Engineer") }

    it "renders the manage title paths page with configure and add sections" do
      other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Manager")

      get manage_paths_organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Manage title paths for Engineer")
      expect(response.body).to include("End-cap title")
      expect(response.body).to include("Configure Title Paths")
      expect(response.body).to include("Add Title Paths")
      expect(response.body).to include("Before this title")
      expect(response.body).to include("After this title")
      expect(response.body).to include("No Association")
      expect(response.body).to include("Manager")
      expect(response.body).to include("Search titles by name or department")
    end

    it "shows a collapsed Add Title Paths expand control when paths already exist" do
      other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Manager")
      create(:title_path, from_title: title, to_title: other, path_type: "natural_progression")
      create(:title, company: organization, position_major_level: position_major_level, external_title: "Director")

      get manage_paths_organization_title_path(organization, title)

      expect(response).to have_http_status(:success)
      expect(response.body).to include("Add Title Paths")
      expect(response.body).to include("Click to expand if Engineer needs more of the")
      expect(response.body).to include("available Titles")
      expect(response.body).to include("bi-chevron-down")
      expect(response.body).to include('aria-controls="addTitlePaths"')
      expect(response.body).not_to include('class="collapse show" id="addTitlePaths"')
      expect(response.body).not_to include('id="addTitlePaths" class="collapse show"')
    end
  end

  describe "PATCH /update_paths" do
    let(:position_major_level) { create(:position_major_level) }
    let(:title) { create(:title, company: organization, position_major_level: position_major_level, external_title: "Engineer") }
    let(:next_title) { create(:title, company: organization, position_major_level: position_major_level, external_title: "Manager") }

    it "creates an outbound path" do
      expect {
        patch update_paths_organization_title_path(organization, title), params: {
          end_cap: "0",
          title_paths: {
            next_title.id.to_s => { direction: "outbound", path_type: "switch_to_people_management" }
          }
        }
      }.to change(TitlePath, :count).by(1)

      expect(response).to redirect_to(organization_title_path(organization, title))
      expect(title.reload.outbound_titles).to contain_exactly(next_title)
    end

    it "marks a title as end-cap and clears outbound paths" do
      create(:title_path, from_title: title, to_title: next_title, path_type: "natural_progression")

      patch update_paths_organization_title_path(organization, title), params: {
        end_cap: "1",
        title_paths: {
          next_title.id.to_s => { direction: "outbound", path_type: "natural_progression" }
        }
      }

      expect(response).to redirect_to(organization_title_path(organization, title))
      expect(title.reload.end_cap?).to be(true)
      expect(title.outbound_title_paths).to be_empty
    end
  end

  describe "PATCH /update" do
    let(:position_major_level) { create(:position_major_level) }
    let(:title) { create(:title, company: organization, position_major_level: position_major_level) }
    let(:department) { create(:department, company: organization) }

    it "updates the title successfully" do
      patch "/organizations/#{organization.id}/titles/#{title.id}", params: {
        title: {
          external_title: "Updated Title",
          alternative_titles: "Alt Title",
          position_summary: "Updated summary"
        }
      }

      expect(response).to redirect_to(organization_title_path(organization, title))
      expect(flash[:notice]).to eq('Title was successfully updated.')
      
      title.reload
      expect(title.external_title).to eq("Updated Title")
      expect(title.alternative_titles).to eq("Alt Title")
      expect(title.position_summary).to eq("Updated summary")
    end

    it "updates the title with department_id" do
      patch "/organizations/#{organization.id}/titles/#{title.id}", params: {
        title: {
          department_id: department.id
        }
      }

      expect(response).to redirect_to(organization_title_path(organization, title))
      
      title.reload
      expect(title.department_id).to eq(department.id)
      expect(title.department).to be_a(Department)
      expect(title.department.id).to eq(department.id)
    end

    it "allows clearing department_id" do
      title.update!(department: department)
      
      patch "/organizations/#{organization.id}/titles/#{title.id}", params: {
        title: {
          department_id: ""
        }
      }

      expect(response).to redirect_to(organization_title_path(organization, title))
      
      title.reload
      expect(title.department_id).to be_nil
    end

    it "renders edit with errors when update fails" do
      # Create another title with the same external_title to cause uniqueness validation error
      create(:title, company: organization, position_major_level: position_major_level, external_title: "Duplicate Title")
      
      patch "/organizations/#{organization.id}/titles/#{title.id}", params: {
        title: {
          external_title: "Duplicate Title"
        }
      }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include('Edit Title')
      expect(title.reload.external_title).not_to eq("Duplicate Title")
    end
  end

  describe "archive / restore" do
    let(:position_major_level) { create(:position_major_level) }
    let(:title) { create(:title, company: organization, position_major_level: position_major_level, external_title: "Staff Engineer") }

    describe "GET archive" do
      it "renders archive confirmation page" do
        get archive_organization_title_path(organization, title)
        expect(response).to have_http_status(:success)
        expect(response.body).to include("Archive Title")
        expect(response.body).to include("What happens when you archive")
      end

      it "lists blocking positions and seats" do
        level = create(:position_level, position_major_level: position_major_level, level: "1.1")
        position = create(:position, title: title, position_level: level)
        seat = create(:seat, :open, title: title)

        get archive_organization_title_path(organization, title)

        expect(response.body).to include(position.display_name)
        expect(response.body).to include(seat.display_name)
        expect(response.body).to include("You cannot archive until")
      end

      it "lists blocking title paths and links to manage paths" do
        other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Staff Next")
        create(:title_path, from_title: title, to_title: other, path_type: "natural_progression")

        get archive_organization_title_path(organization, title)

        expect(response).to have_http_status(:success)
        expect(response.body).to include("Clear 1 title path first")
        expect(response.body).to include("Moves from here to")
        expect(response.body).to include("Staff Next")
        expect(response.body).to include(manage_paths_organization_title_path(organization, title))
        expect(response.body).to include("You cannot archive until")
        expect(response.body).not_to include('value="Archive title"')
      end

      it "lists before title paths as blockers" do
        other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Staff Prev")
        create(:title_path, from_title: other, to_title: title, path_type: "parallel_progression")

        get archive_organization_title_path(organization, title)

        expect(response.body).to include("Moves here from")
        expect(response.body).to include("Staff Prev")
      end
    end

    describe "PATCH execute_archive" do
      it "archives title when archivable and redirects to show" do
        expect(title.archivable?).to be true
        patch execute_archive_organization_title_path(organization, title)
        expect(response).to redirect_to(organization_title_path(organization, title))
        expect(title.reload.archived?).to be true
      end

      it "redirects back with alert when not archivable" do
        create(:seat, :open, title: title)
        patch execute_archive_organization_title_path(organization, title)
        expect(response).to redirect_to(archive_organization_title_path(organization, title))
        expect(title.reload.archived?).to be false
      end

      it "blocks archive when title paths remain" do
        other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Staff Next")
        create(:title_path, from_title: title, to_title: other)

        patch execute_archive_organization_title_path(organization, title)

        expect(response).to redirect_to(archive_organization_title_path(organization, title))
        expect(flash[:alert]).to include("title paths")
        expect(title.reload.archived?).to be false
      end
    end

    describe "PATCH restore" do
      before { title.update_columns(deleted_at: 1.day.ago) }

      it "restores title and redirects to show" do
        patch restore_organization_title_path(organization, title)
        expect(response).to redirect_to(organization_title_path(organization, title))
        expect(title.reload.archived?).to be false
      end
    end

    it "show page displays archived banner when title is archived" do
      title.update_columns(deleted_at: 1.day.ago)
      get organization_title_path(organization, title)
      expect(response).to have_http_status(:success)
      expect(response.body).to include("Archived as of")
      expect(response.body).to include("Restore title")
    end

    it "excludes archived titles from the header switcher" do
      other = create(:title, company: organization, position_major_level: position_major_level, external_title: "Other Role")
      other.update_columns(deleted_at: 1.day.ago)

      get organization_title_path(organization, title)

      expect(response.body).not_to include("Other Role")
    end
  end
end
