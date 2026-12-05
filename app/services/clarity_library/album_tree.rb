# frozen_string_literal: true

module ClarityLibrary
  class AlbumTree
    def self.build(albums, parent_id: nil)
      by_parent = albums.group_by(&:parent_album_id)
      build_nodes(by_parent, parent_id)
    end

    def self.build_nodes(by_parent, parent_id)
      Array(by_parent[parent_id]).sort_by { |album| album.name.to_s.downcase }.map do |album|
        {
          album: album,
          children: build_nodes(by_parent, album.id)
        }
      end
    end
  end
end
