require 'rails_helper'

RSpec.describe Title, type: :model do
  let(:company) { create(:organization) }
  let(:department) { create(:department, company: company) }
  let(:position_major_level) { create(:position_major_level) }
  let(:title) { create(:title, company: company, position_major_level: position_major_level) }

  describe 'validations' do
    it 'is valid with valid attributes' do
      expect(title).to be_valid
    end

    it 'requires company' do
      title.company = nil
      expect(title).not_to be_valid
    end

    it 'requires position_major_level' do
      title.position_major_level = nil
      expect(title).not_to be_valid
    end

    it 'requires external_title' do
      title.external_title = nil
      expect(title).not_to be_valid
    end

    it 'allows blank alternative_titles' do
      title.alternative_titles = nil
      expect(title).to be_valid
    end

    it 'allows blank position_summary' do
      title.position_summary = nil
      expect(title).to be_valid
    end

    describe 'company type validation' do
      it 'allows organizations' do
        expect(title).to be_valid
        expect(title.company).to be_an(Organization)
      end
    end

    describe 'department validation' do
      it 'is valid with a department from the same company' do
        title.department = department
        expect(title).to be_valid
      end

      it 'is invalid with a department from a different company' do
        other_company = create(:organization)
        other_department = create(:department, company: other_company)
        title.department = other_department
        expect(title).not_to be_valid
        expect(title.errors[:department]).to include('must belong to the same company')
      end
    end

    describe 'composite uniqueness' do
      it 'allows same external_title with different companies' do
        other_company = create(:organization)
        create(:title, company: company, position_major_level: position_major_level, external_title: 'Software Engineer')
        
        new_title = build(:title, company: other_company, position_major_level: position_major_level, external_title: 'Software Engineer')
        expect(new_title).to be_valid
      end

      it 'allows same external_title with different position_major_levels' do
        other_level = create(:position_major_level)
        create(:title, company: company, position_major_level: position_major_level, external_title: 'Software Engineer')
        
        new_title = build(:title, company: company, position_major_level: other_level, external_title: 'Software Engineer')
        expect(new_title).to be_valid
      end

      it 'prevents duplicate external_title within same company and level' do
        create(:title, company: company, position_major_level: position_major_level, external_title: 'Software Engineer')
        
        duplicate = build(:title, company: company, position_major_level: position_major_level, external_title: 'Software Engineer')
        expect(duplicate).not_to be_valid
      end
    end
  end

  describe 'associations' do
    it 'belongs to a company' do
      expect(title.company_id).to eq(company.id)
    end

    it 'belongs to a position_major_level' do
      expect(title.position_major_level).to eq(position_major_level)
    end

    it 'belongs to a department optionally' do
      title.department = department
      title.save!
      expect(title.department).to eq(department)
    end

    it 'has one published external reference' do
      expect(title.published_external_reference).to be_nil
    end

    it 'has one draft external reference' do
      expect(title.draft_external_reference).to be_nil
    end
  end

  describe 'scopes' do
    it 'orders by external_title' do
      type1 = create(:title, external_title: 'Zebra')
      type2 = create(:title, external_title: 'Alpha')
      type3 = create(:title, external_title: 'Beta')
      
      expect(Title.ordered).to eq([type2, type3, type1])
    end

    describe '.for_company' do
      let(:other_company) { create(:organization) }
      let!(:title1) { create(:title, company: company) }
      let!(:title2) { create(:title, company: other_company) }

      it 'returns titles for specific company' do
        expect(Title.for_company(company)).to include(title1)
        expect(Title.for_company(company)).not_to include(title2)
      end
    end

    describe '.for_department' do
      let!(:dept_title) { create(:title, company: company, department: department) }
      let!(:no_dept_title) { create(:title, company: company, department: nil) }

      it 'returns titles for specific department' do
        expect(Title.for_department(department)).to include(dept_title)
        expect(Title.for_department(department)).not_to include(no_dept_title)
      end
    end

    describe 'archive scopes' do
      let!(:active_title) { create(:title, company: company, external_title: 'Active Role') }
      let!(:archived_title) do
        create(:title, company: company, external_title: 'Archived Role').tap { |t| t.archive! }
      end

      it 'unarchived excludes archived titles' do
        expect(Title.unarchived).to include(active_title)
        expect(Title.unarchived).not_to include(archived_title)
      end

      it 'archived includes only archived titles' do
        expect(Title.archived).to include(archived_title)
        expect(Title.archived).not_to include(active_title)
      end
    end
  end

  describe 'archive' do
    let(:position_level) { create(:position_level, position_major_level: position_major_level) }

    it 'archives and restores' do
      expect(title.archived?).to be false
      title.archive!
      expect(title.reload.archived?).to be true
      title.restore!
      expect(title.reload.archived?).to be false
    end

    it 'is not archivable when an unarchived position exists' do
      create(:position, title: title, position_level: position_level)
      expect(title.archivable?).to be false
    end

    it 'is archivable when positions are archived' do
      position = create(:position, title: title, position_level: position_level)
      position.archive!
      expect(title.archivable?).to be true
    end

    it 'is not archivable when a non-archived seat uses the title' do
      create(:seat, :open, title: title)
      expect(title.archivable?).to be false
    end

    it 'treats archived seats as cleared' do
      create(:seat, :archived, title: title)
      expect(title.archivable?).to be true
    end

    it 'is not archivable when a secondary seat_title links a non-archived seat' do
      other_title = create(:title, company: company, position_major_level: position_major_level, external_title: 'Other')
      seat = create(:seat, :open, title: other_title)
      seat.seat_titles.create!(title: title)
      expect(title.archivable?).to be false
    end

    it 'is not archivable when an outbound title path exists' do
      other = create(:title, company: company, position_major_level: position_major_level, external_title: 'Next')
      create(:title_path, from_title: title, to_title: other)
      expect(title.archivable?).to be false
      expect(title.blocking_title_paths).to exist
    end

    it 'is not archivable when an inbound title path exists' do
      other = create(:title, company: company, position_major_level: position_major_level, external_title: 'Prev')
      create(:title_path, from_title: other, to_title: title)
      expect(title.archivable?).to be false
    end

    it 'is archivable after title paths are cleared' do
      other = create(:title, company: company, position_major_level: position_major_level, external_title: 'Next')
      path = create(:title_path, from_title: title, to_title: other)
      path.destroy!
      expect(title.archivable?).to be true
    end
  end

  describe 'instance methods' do
    it 'returns display name' do
      expect(title.display_name).to eq(title.external_title)
    end

    it 'returns published URL' do
      expect(title.published_url).to be_nil
    end

    it 'returns draft URL' do
      expect(title.draft_url).to be_nil
    end

    describe 'entry_position and exit_position' do
      it 'returns nil when the title has no positions' do
        expect(title.entry_position).to be_nil
        expect(title.exit_position).to be_nil
      end

      it 'returns the earliest and latest unarchived positions by level' do
        level_low = create(:position_level, position_major_level: position_major_level, level: '2.1')
        level_mid = create(:position_level, position_major_level: position_major_level, level: '2.2')
        level_high = create(:position_level, position_major_level: position_major_level, level: '2.3')
        entry = create(:position, title: title, position_level: level_low)
        create(:position, title: title, position_level: level_mid)
        exit_pos = create(:position, title: title, position_level: level_high)

        expect(title.entry_position).to eq(entry)
        expect(title.exit_position).to eq(exit_pos)
      end
    end

    describe '#active_teammate_count' do
      it 'counts unique teammates with an active tenure on any position of this title' do
        level_one = create(:position_level, position_major_level: position_major_level, level: '2.1')
        level_two = create(:position_level, position_major_level: position_major_level, level: '2.2')
        junior = create(:position, title: title, position_level: level_one)
        senior = create(:position, title: title, position_level: level_two)
        first_teammate = CompanyTeammate.find(create(:company_teammate, organization: company).id)
        second_teammate = CompanyTeammate.find(create(:company_teammate, organization: company).id)
        ended_teammate = CompanyTeammate.find(create(:company_teammate, organization: company).id)

        create(:employment_tenure, teammate: first_teammate, company: company, started_at: 1.month.ago).update!(position: junior)
        create(:employment_tenure, teammate: second_teammate, company: company, started_at: 1.month.ago).update!(position: senior)
        create(:employment_tenure, teammate: ended_teammate, company: company, started_at: 2.months.ago, ended_at: 1.day.ago).update!(position: junior)

        expect(title.active_teammate_count).to eq(2)
      end
    end
  end
end
