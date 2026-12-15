# frozen_string_literal: true

module QuickViewHelper
  # Folder counts in Quick View rails: direct objects, and total including
  # nested folders. When they match, show only the direct count.
  def quick_view_folder_count_label(direct_count, total_count = nil)
    direct = direct_count.to_i
    total = total_count.nil? ? direct : total_count.to_i
    if total > direct
      "(#{direct}/#{total})"
    else
      "(#{direct})"
    end
  end
end
