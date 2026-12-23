#if canImport(SwiftUI)
    import SwiftUI

    /// Computes where the vertices of a diagram go, and which way its lines take.
    ///
    /// A graph layout is for a graph what a `Layout` is for a stack: it knows the size of every vertex, and sets positions. It knows the edges,
    /// too:
    ///
    /// ```swift
    /// /// Puts each vertex to the right of the one before, and lower.
    /// struct StairsLayout: GraphLayout {
    ///     func arrange(_ placement: inout GraphPlacement) {
    ///         var corner = CGPoint.zero
    ///         for vertex in placement.vertices {
    ///             placement.place(vertex, at: CGPoint(x: corner.x + vertex.size.width / 2, y: corner.y + vertex.size.height / 2))
    ///             corner = CGPoint(x: corner.x + vertex.size.width + 20, y: corner.y + vertex.size.height + 20)
    ///         }
    ///     }
    /// }
    ///
    /// GraphDiagram(steps).graphDiagramStyle(.arranged(by: StairsLayout()))
    /// ```
    ///
    /// Make a layout `Equatable` if its work takes a while. SwiftUI then repeats it only when the layout, the graph or the size of a vertex
    /// changes, and not whenever it updates the view.
    ///
    /// ``LayeredGraphLayout``, ``CircularGraphLayout`` and ``FixedGraphLayout`` conform to this protocol, and use nothing that your own layout
    /// cannot use.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public protocol GraphLayout: Sendable {
        /// Sets the position of each vertex, and the route of each edge that should not be a straight line.
        ///
        /// SwiftUI can call it on any thread.
        func arrange(_ placement: inout GraphPlacement)
    }

    /// The vertices and edges that a ``GraphLayout`` puts in place.
    ///
    /// Positions count from the top left corner of the diagram in every language.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphPlacement {
        /// A vertex to place.
        public struct Vertex: Identifiable {
            /// The vertex of the graph. Use `id.base as? String` to get back a vertex of type `String`.
            public let id: AnyHashable
            /// The size of the view that shows the vertex.
            public let size: CGSize
            /// The position in ``GraphPlacement/vertices``.
            public let index: Int
        }

        /// An edge to route.
        public struct Edge: Identifiable {
            /// Tells the edge apart from the others.
            public let id: GraphDiagramStyleConfiguration.Edge.ID
            /// The vertex the edge leaves.
            public let source: Vertex
            /// The vertex the edge enters.
            public let destination: Vertex
            /// The position in ``GraphPlacement/edges``.
            public let index: Int
            let lane: Lane

            /// Whether the edge leads back to the vertex it leaves.
            public var isLoop: Bool { source.index == destination.index }

            /// The number of edges that connect the same two vertices, in either direction. It is 1 if there are no others.
            public var parallelCount: Int { lane.count }

            /// The position among the edges that connect the same two vertices.
            public var parallelIndex: Int { lane.index }

            /// How far a loop extends from its vertex. Several loops at one vertex enclose each other.
            public var loopReach: CGFloat { lane.reach }
        }

        /// The vertices, in the order of the graph.
        public let vertices: [Vertex]

        /// The edges, in the order of the graph.
        public let edges: [Edge]

        /// The reading direction. Use it if the layout should be mirrored in some languages.
        public let layoutDirection: LayoutDirection

        /// The size of the diagram, or nil for a size that contains all vertices, loops and routes.
        public var size: CGSize?

        /// Areas with a meaning, such as layers or lanes. ``GraphProxy/areas`` passes them on to the views around the diagram.
        public var areas: [CGRect] = []

        private(set) var positions: [CGPoint?]
        private(set) var routes: [GraphRoute?]
        private let numbers: [AnyHashable: Int]

        init(vertices: [Vertex], edges: [Edge], layoutDirection: LayoutDirection) {
            self.vertices = vertices
            self.edges = edges
            self.layoutDirection = layoutDirection
            positions = vertices.map { _ in nil }
            routes = edges.map { _ in nil }
            numbers = Dictionary(vertices.map { ($0.id, $0.index) }) { first, _ in first }
        }

        /// Finds a vertex of the graph, or nil if it is not in the diagram.
        public func vertex(_ id: some Hashable) -> Vertex? { numbers[AnyHashable(id)].map { vertices[$0] } }

        /// The center of a vertex, or nil if it has no position yet.
        public func position(of vertex: Vertex) -> CGPoint? { positions[vertex.index] }

        /// Puts the center of a vertex at a point.
        ///
        /// A vertex without a position goes to the top left corner.
        public mutating func place(_ vertex: Vertex, at center: CGPoint) { positions[vertex.index] = center }

        /// Leads the line of an edge along a route.
        ///
        /// A line without a route takes the direct way.
        public mutating func route(_ edge: Edge, along route: GraphRoute) { routes[edge.index] = route }

        /// The space for all vertices, loops and routes.
        var fittingSize: CGSize {
            var size = CGSize.zero
            func include(_ point: CGPoint) {
                size.width = max(size.width, point.x)
                size.height = max(size.height, point.y)
            }
            for vertex in vertices {
                let center = positions[vertex.index] ?? .zero
                include(center + CGSize(width: vertex.size.width / 2, height: vertex.size.height / 2))
            }
            for edge in edges {
                for point in routes[edge.index]?.points ?? [] { include(point) }
                guard edge.isLoop else { continue }
                let side = (routes[edge.index]?.source.side ?? .trailing).direction
                let center = positions[edge.source.index] ?? .zero
                let (width, height) = (edge.source.size.width / 2 + edge.loopReach, edge.source.size.height / 2 + edge.loopReach)
                include(CGPoint(x: center.x + side.dx * width, y: center.y + side.dy * height))
            }
            return size
        }
    }

    /// The way of a line from one vertex to another.
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct GraphRoute: Hashable, Sendable {
        /// Where a line meets a vertex.
        public struct End: Hashable, Sendable {
            /// The side of the vertex, or nil for the one that is closest to the rest of the line. Leading is always on the left.
            public var side: Edge?

            /// How far from the middle of the side the line is.
            public var offset: CGFloat

            /// How far from the center of the vertex the line stays at a right angle to the side. Zero lets it turn right away.
            public var length: CGFloat

            /// Creates an end of a line.
            ///
            /// - Parameters:
            ///   - side: The side of the vertex, or nil for the one that is closest to the rest of the line.
            ///   - offset: How far from the middle of the side the line is.
            ///   - length: How far from the center of the vertex the line stays at a right angle to the side.
            public init(side: Edge? = nil, offset: CGFloat = 0, length: CGFloat = 0) {
                (self.side, self.offset, self.length) = (side, offset, length)
            }
        }

        /// The points between the two vertices that the line passes.
        public var points: [CGPoint]

        /// Where the line leaves the source. A loop leaves and returns on this side.
        public var source: End

        /// Where the line enters the destination.
        public var destination: End

        /// Whether the line runs against the usual direction of the layout, for example because the edge closes a cycle.
        public var isReversed: Bool

        /// Creates a route.
        ///
        /// - Parameters:
        ///   - points: The points between the two vertices that the line passes.
        ///   - source: Where the line leaves the source.
        ///   - destination: Where the line enters the destination.
        ///   - isReversed: Whether the line runs against the usual direction of the layout.
        public init(through points: [CGPoint] = [], from source: End = End(), to destination: End = End(), isReversed: Bool = false) {
            (self.points, self.source, self.destination, self.isReversed) = (points, source, destination, isReversed)
        }
    }

    extension Edge {
        /// The direction away from a view on this side.
        var direction: CGVector {
            switch self {
                case .top: CGVector(dx: 0, dy: -1)
                case .bottom: CGVector(dx: 0, dy: 1)
                case .leading: CGVector(dx: -1, dy: 0)
                case .trailing: CGVector(dx: 1, dy: 0)
            }
        }
    }

    /// Tells apart the edges that connect the same two vertices.
    struct Lane: Hashable, Sendable {
        /// The position among them.
        var index = 0
        var count = 1
        /// Whether the edge has the same direction as the first of them.
        var isForward = true

        func offset(step: CGFloat) -> CGFloat { (CGFloat(index) - CGFloat(count - 1) / 2) * step }

        var reach: CGFloat { 16 + 8 * CGFloat(index) }
    }
#endif
