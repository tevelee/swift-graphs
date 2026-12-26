#if canImport(SwiftUI)
    import SwiftUI

    /// Placement preferences that a custom diagram layout can interpret in its own coordinate system.
    public struct GraphDiagramLayoutConfiguration: Sendable {
        /// The requested alignment. Defaults to the center.
        public internal(set) var alignment: UnitPoint = .center
        /// The requested gap in points, or nil to use the layout's default.
        public internal(set) var spacing: CGFloat?
        /// The gap between siblings, or nil to use the layout's default.
        public internal(set) var siblingSpacing: CGFloat?
    }

    extension GraphDiagramLayout {
        struct Options {
            var configuration = GraphDiagramLayoutConfiguration()
            var precedes: ((Vertex, Vertex) -> Bool)?
            var routing: GraphEdgeRouting?

            func ordered(_ indices: [Int], in vertices: [Vertex]) -> [Int] {
                guard let precedes else { return indices }
                return indices.sorted { precedes(vertices[$0], vertices[$1]) }
            }
        }

        /// Aligns layers and their vertices, or vertices within grid cells.
        ///
        /// In a vertical layout, use `.leading` or `.trailing` to align the rows.
        /// In a horizontal layout, use `.top` or `.bottom` to align columns.
        /// A corner such as `.topLeading` also aligns unequal labels within a layer.
        public func alignment(_ anchor: UnitPoint) -> Self {
            var result = self
            result.options.configuration.alignment = anchor
            return result
        }

        /// Stably sorts siblings within each layer, grid entries, ring vertices
        /// or the inputs to a custom layout. The graph and its edge order stay intact.
        /// On automatic paths and cycles, picks the starting endpoint or vertex
        /// and breaks ties between neighbors while preserving connectivity.
        public func ordered(by precedes: @escaping (Vertex, Vertex) -> Bool) -> Self {
            var result = self
            result.options.precedes = precedes
            return result
        }

        /// Sets the gap between layers, grid cells or adjacent vertices on a ring.
        /// Negative values are treated as zero.
        public func spacing(_ points: CGFloat) -> Self {
            var result = self
            result.options.configuration.spacing = max(0, points)
            return result
        }

        /// Sets the gap between vertices within each layer, or between grid columns.
        /// Negative values are treated as zero.
        public func siblingSpacing(_ points: CGFloat) -> Self {
            var result = self
            result.options.configuration.siblingSpacing = max(0, points)
            return result
        }

        /// Overrides the style's preferred routing for this layout.
        /// The view modifier `graphEdgeRouting(_:)` takes precedence.
        public func edgeRouting(_ routing: GraphEdgeRouting) -> Self {
            var result = self
            result.options.routing = routing
            return result
        }
    }
#endif
