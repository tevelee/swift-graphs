#if canImport(SwiftUI)
    import Graphs
    import SwiftUI

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    struct GraphHighlights<Vertex: Hashable, Edge> {
        var vertices: [Vertex: Color] = [:]
        // Keep the diagram usable with non-hashable edges. Only an explicit edge
        // highlight needs the set captured by each lookup.
        var edgeGroups: [(Edge) -> Color?] = []
        var dimmedOpacity: Double = 1
        var partition: VertexPartition<Vertex>?
        var palette: [Color] = []

        func vertex(_ vertex: Vertex) -> Color? { vertices[vertex] }

        func edge(_ edge: Edge) -> Color? {
            for lookup in edgeGroups.reversed() {
                if let tint = lookup(edge) { return tint }
            }
            return nil
        }

        func opacity(for highlight: Color?) -> Double {
            guard highlight == nil, !vertices.isEmpty || !edgeGroups.isEmpty else { return 1 }
            return dimmedOpacity
        }

        func componentTint(for vertex: Vertex) -> Color? {
            guard !palette.isEmpty, let index = partition?.groupIndex(for: vertex) else { return nil }
            return palette[index % palette.count]
        }

        func componentTint(from source: Vertex, to destination: Vertex) -> Color? {
            guard partition?.areInSameGroup(source, destination) == true else { return nil }
            return componentTint(for: source)
        }
    }

    @available(macOS 13, iOS 16, tvOS 16, watchOS 9, *)
    extension GraphDiagram {
        /// Tints the vertices and edges of a path. A missing path leaves the diagram unchanged.
        public func highlight(_ path: GraphPath<Vertex, Edge>?, tint: Color = .accentColor) -> Self where Edge: Hashable {
            guard let path else { return self }
            return highlight(vertices: path.vertices, tint: tint).highlight(edges: path.edges, tint: tint)
        }

        /// Highlights these vertices. Later highlights take precedence for shared descriptors.
        public func highlight(vertices: some Sequence<Vertex>, tint: Color = .accentColor) -> Self {
            var result = self
            for vertex in vertices { result.highlights.vertices[vertex] = tint }
            return result
        }

        /// Highlights all occurrences of the supplied edge descriptors.
        public func highlight(edges: some Sequence<Edge>, tint: Color = .accentColor) -> Self where Edge: Hashable {
            let members = Set(edges)
            guard !members.isEmpty else { return self }
            var result = self
            result.highlights.edgeGroups.append { members.contains($0) ? tint : nil }
            return result
        }

        /// Reduces the opacity of vertices and edges outside the combined highlights.
        /// Empty highlights leave the diagram at full opacity. Opacity is clamped to 0...1.
        public func dimUnhighlighted(_ opacity: Double = 0.25) -> Self {
            var result = self
            result.highlights.dimmedOpacity = min(1, max(0, opacity))
            return result
        }

        /// Colors each group and the edges within it. Supply the partition of a
        /// connected components result, a community detection result, or your own groups.
        ///
        /// Colors repeat in group order. An empty palette clears the component colors.
        /// Explicit tints override component colors, and highlights override both.
        public func colorByComponent(
            _ partition: VertexPartition<Vertex>,
            palette: [Color] = [.indigo, .teal, .orange, .pink, .blue, .purple]
        ) -> Self {
            var result = self
            result.highlights.partition = partition
            result.highlights.palette = palette
            return result
        }

        /// Reads a color from a vertex property map.
        public func vertexTint(_ colors: some PropertyMap<Vertex, Color>) -> Self {
            vertexTint { colors[$0] }
        }

        /// Reads a sparse vertex color map. Missing entries keep the fallback color.
        public func vertexTint(_ colors: some PropertyMap<Vertex, Color?>) -> Self {
            vertexTint { colors[$0] }
        }

        /// Reads a color from an edge property map.
        public func edgeTint(_ colors: some PropertyMap<Edge, Color>) -> Self {
            edgeTint { colors[$0] }
        }

        /// Reads a sparse edge color map. Missing entries keep the fallback color.
        public func edgeTint(_ colors: some PropertyMap<Edge, Color?>) -> Self {
            edgeTint { colors[$0] }
        }

        /// Groups vertices by the values in a property map.
        /// A vertex partition uses its group indices and skips unassigned vertices.
        @_disfavoredOverload
        public func graphClusters<Key: Hashable, Content: View>(
            by groups: some PropertyMap<Vertex, Key>,
            padding: CGFloat = 12,
            @ViewBuilder _ content: @escaping (Key) -> Content
        ) -> Self {
            graphClusters(by: { groups[$0] }, padding: padding, content)
        }

        /// Draws a background for every nonempty group with visible members.
        /// The content receives the original group index. Unassigned vertices are skipped.
        public func graphClusters<Content: View>(
            by partition: VertexPartition<Vertex>,
            padding: CGFloat = 12,
            @ViewBuilder _ content: @escaping (Int) -> Content
        ) -> Self {
            graphClusters(by: partition.groupIndex, padding: padding) { index in
                if let index { content(index) }
            }
        }
    }
#endif
