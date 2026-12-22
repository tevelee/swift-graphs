/// A round trip that uses every edge at least once.
public struct EdgeTour<Vertex, Edge, Cost> {
    /// The whole trip. It starts and ends at the same vertex.
    public let path: Path<Vertex, Edge>
    /// The edges used more than once, listed once for each repetition.
    public let repeatedEdges: [Edge]
    /// The sum of the edge costs, including repetitions.
    public let cost: Cost
    /// Whether no other trip over all edges costs less. It is false where the best choice of repetitions would take too long to find.
    public let isOptimal: Bool

    /// Creates a tour from its parts.
    @inlinable
    public init(path: Path<Vertex, Edge>, repeatedEdges: [Edge], cost: Cost, isOptimal: Bool) {
        self.path = path
        self.repeatedEdges = repeatedEdges
        self.cost = cost
        self.isOptimal = isOptimal
    }
}

extension EdgeTour: Sendable where Vertex: Sendable, Edge: Sendable, Cost: Sendable {}
extension EdgeTour: Equatable where Vertex: Equatable, Edge: Equatable, Cost: Equatable {}
extension EdgeTour: Hashable where Vertex: Hashable, Edge: Hashable, Cost: Hashable {}

#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds a cheap round trip that uses every edge at least once.
        ///
        /// Use it for snow plows, mail carriers and inspections. This is known as the Chinese postman problem.
        ///
        /// ```swift
        /// let tour = streets.undirected().shortestTourOfEdges(startingAt: "Depot", weight: .value)
        /// ```
        ///
        /// On a directed graph, the trip follows the direction of each edge, and the result is always the cheapest. On an undirected view,
        /// it can use each edge either way. The result is the cheapest one if up to 16 vertices have an odd number of edges, and close to
        /// it otherwise. Repetitions are listed in ``EdgeTour/repeatedEdges``.
        ///
        /// - Parameters:
        ///   - start: Where the trip starts and ends. By default, it is the first vertex with an edge.
        ///   - weight: The cost of each edge. Mark costs of a signed type with ``CostDefinition/nonnegative(_:)``.
        /// - Returns: The trip, or nil if no round trip from the start can reach every edge. A graph without edges gives a trip that stays
        ///   at the start, and an empty graph gives nil.
        @inlinable
        public func shortestTourOfEdges<Weight: NonnegativeWeight>(
            startingAt start: VertexDescriptor? = nil,
            weight: CostDefinition<Self, Weight>
        ) -> EdgeTour<VertexDescriptor, EdgeDescriptor, Weight.Distance>? {
            let cancellation = GraphCancellation(Self.self)
            let vertices = Array(cancellation.elements(self.vertices()))
            var numbers: [VertexDescriptor: Int] = [:]
            for (number, vertex) in vertices.enumerated() { numbers[vertex] = number }
            var planner = TourPlanner<Weight.Distance>(vertexCount: vertices.count)
            var edges: [EdgeDescriptor] = []
            for (number, vertex) in vertices.enumerated() {
                for edge in cancellation.elements(outgoingEdges(of: vertex)) {
                    guard let destination = destination(of: edge).flatMap({ numbers[$0] }) else { continue }
                    edges.append(edge)
                    planner.addArc(from: number, to: destination, cost: weight.costToExplore(edge, self).distance)
                }
            }
            guard !cancellation.hasRunOut else { return nil }
            planner.twins = twins(of: edges) {
                planner.arcs[$0].source == planner.arcs[$1].destination && planner.arcs[$0].destination == planner.arcs[$1].source
            }
            guard let first = start.map({ numbers[$0] }) ?? planner.arcs.first?.source ?? vertices.indices.first,
                let tour = planner.tour(from: first, cancellation)
            else { return nil }
            return EdgeTour(
                path: Path(
                    source: vertices[first],
                    destination: vertices[first],
                    vertices: [vertices[first]] + tour.arcs.map { vertices[planner.arcs[$0].destination] },
                    edges: tour.arcs.map { edges[$0] }
                ),
                repeatedEdges: tour.repeated.map { edges[$0] },
                cost: tour.arcs.reduce(.zero) { $0 + planner.arcs[$1].cost },
                isOptimal: tour.isOptimal
            )
        }

        /// For an undirected graph, matches the two directions of each edge.
        @inlinable
        func twins(of edges: [EdgeDescriptor], areOpposite: (Int, Int) -> Bool) -> [Int]? {
            guard let view = self as? any UndirectedIncidenceGraph, view.exposesBothIncidences else { return nil }
            func match<G: UndirectedIncidenceGraph>(_ graph: G) -> [Int]? {
                guard let identity = graph.edgeIdentity(of:) as? (EdgeDescriptor) -> G.EdgeIdentity else { return nil }
                var twins = Array(edges.indices)
                var waiting: [G.EdgeIdentity: [Int]] = [:]
                for (index, edge) in edges.enumerated() {
                    let key = identity(edge)
                    if let match = waiting[key]?.firstIndex(where: { areOpposite($0, index) }), let twin = waiting[key]?.remove(at: match) {
                        twins[index] = twin
                        twins[twin] = index
                    } else {
                        waiting[key, default: []].append(index)
                    }
                }
                return twins
            }
            return match(view)
        }
    }
#endif
