class AddJobPostingUrlToSeats < ActiveRecord::Migration[8.0]
  def change
    add_column :seats, :job_posting_url, :string
  end
end
