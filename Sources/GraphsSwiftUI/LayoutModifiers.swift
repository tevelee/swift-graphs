#if canImport(SwiftUI)
    import SwiftUI

    /// Placement preferences that a custom diagram layout can interpret in its own coordinate system.
    public struct GraphDiagramLayoutConfiguration: Sendable {
        /// Angular origin for a ring, measured clockwise from the positive x-axis.
        public internal(set) var startAngle: Angle = .degrees(-90)
        /// Whether ring order runs clockwise in left-to-right coordinates.
        public internal(set) var clockwise = true
        /// An explicit radius in points, or nil to fit labels automatically.
        public internal(set) var radius: CGFloat?
        /// Horizontal spacing override.
        public internal(set) var horizontalSpacing: CGFloat?
        /// Vertical spacing override.
        public internal(set) var verticalSpacing: CGFloat?
        /// Whether layered layouts should try to reduce crossings.
        public var minimizesCrossings: Bool { crossingPasses > 0 }
        /// Maximum number of alternating layer sweeps. Zero leaves the input order alone.
        public internal(set) var crossingPasses = 0
        /// The requested alignment. Defaults to the center.
        public internal(set) var alignment: UnitPoint = .center
        /// The requested gap in points, or nil to use the layout's default.
        public internal(set) var spacing: CGFloat?
        /// The gap between siblings, or nil to use the layout's default.
        public internal(set) var siblingSpacing: CGFloat?
    }

    extension GraphDiagramLayout {
        /// Preferences available when preparing a layout.
        public struct Options {
            /// Placement preferences, including overrides from chained modifiers.
            public internal(set) var configuration = GraphDiagramLayoutConfiguration()
            /// Fixed ports to use when drawing the resulting placement.
            public internal(set) var ports: GraphEdgePorts?
            var reverse = false
            /// The requested ordering, if any.
            public internal(set) var precedes: ((Vertex, Vertex) -> Bool)?
            /// Preferred edge routing.
            public internal(set) var routing: GraphEdgeRouting?

            /// Stably sorts the indices with the caller's comparator.
            public func ordered(_ indices: [Int], in vertices: [Vertex]) -> [Int] {
                guard let precedes else { return indices }
                return indices.sorted { precedes(vertices[$0], vertices[$1]) }
            }
        }

        /// Reverses the direction of progression while keeping label contents upright.
        public func reversed() -> Self {
            var result = self
            result.options.reverse.toggle()
            return result
        }

        /// Alternates between predecessor and successor order, keeping the best
        /// arrangement found for adjacent layers. Explicit sibling ordering takes
        /// precedence. Set passes to one for a single forward sweep.
        public func minimizeCrossings(_ enabled: Bool = true, passes: Int = 4) -> Self {
            var result = self
            result.options.configuration.crossingPasses = enabled ? max(0, passes) : 0
            return result
        }

        /// Sets the angular position of the first vertex. Zero points right.
        public func startAngle(_ angle: Angle) -> Self {
            var result = self
            result.options.configuration.startAngle = angle
            return result
        }

        /// Chooses the direction of a circular layout.
        public func clockwise(_ clockwise: Bool) -> Self {
            var result = self
            result.options.configuration.clockwise = clockwise
            return result
        }

        /// Uses a fixed ring radius in points. Small radii can overlap labels.
        public func radius(_ radius: CGFloat) -> Self {
            var result = self
            result.options.configuration.radius = max(0, radius)
            return result
        }

        /// Sets the two physical gaps in a grid or a layered layout.
        public func spacing(horizontal: CGFloat, vertical: CGFloat) -> Self {
            var result = self
            result.options.configuration.horizontalSpacing = max(0, horizontal)
            result.options.configuration.verticalSpacing = max(0, vertical)
            return result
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
