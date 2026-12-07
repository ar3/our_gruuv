# frozen_string_literal: true

module AgentTools
  module ClarityAlbumSerializers
    module_function

    def row(context, album, counts:)
      count = counts[album.id] || { viewable_count: 0, restricted_count: 0 }
      {
        name: album.name,
        path: RecordPaths.clarity_album_path(context, album),
        parent_path: album.parent_album ? RecordPaths.clarity_album_path(context, album.parent_album) : nil,
        viewable_document_count: count[:viewable_count],
        restricted_document_count: count[:restricted_count]
      }
    end

    def tree(context, nodes, counts:)
      Array(nodes).map do |node|
        row(context, node[:album], counts: counts).merge(
          children: tree(context, node[:children], counts: counts)
        )
      end
    end
  end
end
