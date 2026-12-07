# frozen_string_literal: true

class UniqueActiveClarityAlbumNames < ActiveRecord::Migration[7.2]
  def up
    rename_colliding_active_album_names!

    execute <<~SQL.squish
      UPDATE clarity_albums
      SET name = btrim(name)
      WHERE name <> btrim(name)
    SQL

    add_index :clarity_albums,
              "organization_id, COALESCE(parent_album_id, 0), lower(btrim(name))",
              unique: true,
              where: "deleted_at IS NULL",
              name: "index_clarity_albums_on_active_parent_name"
  end

  def down
    remove_index :clarity_albums, name: "index_clarity_albums_on_active_parent_name"
  end

  private

  def rename_colliding_active_album_names!
    rows = select_all(<<~SQL.squish)
      SELECT id, organization_id, parent_album_id, name
      FROM clarity_albums
      WHERE deleted_at IS NULL
      ORDER BY id
    SQL

    seen = Hash.new { |hash, key| hash[key] = [] }
    rows.each do |row|
      key = [
        row["organization_id"],
        row["parent_album_id"] || 0,
        row["name"].to_s.strip.downcase
      ]
      seen[key] << row
    end

    seen.each_value do |group|
      next if group.size < 2

      group.drop(1).each_with_index do |row, index|
        suffix = index + 2
        new_name = "#{row['name'].to_s.strip} (#{suffix})"
        execute(
          ActiveRecord::Base.sanitize_sql_array(
            ["UPDATE clarity_albums SET name = ? WHERE id = ?", new_name, row["id"]]
          )
        )
      end
    end
  end
end
