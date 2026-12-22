/// A tree of edges that connects chosen vertices, also known as a Steiner tree.
public struct ConnectingNetwork<Vertex: Hashable, Edge, Cost> {
    /// The chosen vertices, and those that the network passes through to connect them.
    public let vertices: Set<Vertex>
    /// The edges of the network. There is exactly one way from each vertex to every other.
    public let edges: [Edge]
    /// The sum of the edge costs.
    public let cost: Cost
    /// Whether no other network costs less. The approximate strategy does not know, so it reports false.
    public let isOptimal: Bool

    /// Creates a network from its parts.
    @inlinable
    public init(vertices: Set<Vertex>, edges: [Edge], cost: Cost, isOptimal: Bool) {
        self.vertices = vertices
        self.edges = edges
        self.cost = cost
        self.isOptimal = isOptimal
    }
}

extension ConnectingNetwork: Sendable where Vertex: Sendable, Edge: Sendable, Cost: Sendable {}
extension ConnectingNetwork: Equatable where Edge: Equatable, Cost: Equatable {}
extension ConnectingNetwork: Hashable where Edge: Hashable, Cost: Hashable {}

/// How to look for a cheap network between chosen vertices.
public struct ConnectingNetworkStrategy: Hashable, Sendable {
    @usableFromInline enum Kind: Sendable { case automatic, exact, approximate }
    @usableFromInline let kind: Kind

    @usableFromInline init(kind: Kind) { self.kind = kind }

    /// Finds the cheapest network for up to 8 vertices, and a cheap one for more.
    public static let automatic = Self(kind: .automatic)

    /// Finds the cheapest network with the Dreyfus–Wagner algorithm. Supports up to 12 vertices to connect.
    ///
    /// - Complexity: O(3ᵏ · V + 2ᵏ · E log V) time and O(2ᵏ · V) space for k vertices to connect.
    public static let exact = Self(kind: .exact)

    /// Grows a network from one of the vertices to the nearest of the others, then replaces parts of it while that makes it cheaper.
    ///
    /// The result costs less than twice as much as the cheapest network, and usually very little more.
    ///
    /// - Complexity: O(k · E log V) time for each of up to 8 start vertices and for each replaced part.
    public static let approximate = Self(kind: .approximate)
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
        /// Connects some vertices at a low total cost.
        ///
        /// Use it to plan cables, pipes or roads between places. The network can pass through any other vertex where that saves cost.
        /// To connect all vertices of a graph, use a minimum spanning tree.
        ///
        /// ```swift
        /// let cables = streets.cheapestNetwork(connecting: ["Library", "School", "Station"], weight: .value)
        /// ```
        ///
        /// The direction of the edges does not matter.
        ///
        /// - Parameters:
        ///   - places: The vertices to connect. Repeated vertices count once.
        ///   - weight: The cost of each edge. Mark costs of a signed type with ``CostDefinition/nonnegative(_:)``.
        ///   - strategy: How to look for the network. By default, up to 8 vertices get the cheapest one.
        /// - Returns: The network, or nil if the graph does not connect the vertices.
        @inlinable
        public func cheapestNetwork<Weight: NonnegativeWeight>(
            connecting places: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, Weight>,
            using strategy: ConnectingNetworkStrategy = .automatic
        ) -> ConnectingNetwork<VertexDescriptor, EdgeDescriptor, Weight.Distance>? {
            let cancellation = GraphCancellation(Self.self)
            let vertices = Array(cancellation.elements(self.vertices()))
            var numbers: [VertexDescriptor: Int] = [:]
            for (number, vertex) in vertices.enumerated() { numbers[vertex] = number }
            var finder = NetworkFinder<Weight.Distance>(vertexCount: vertices.count)
            var listed: [EdgeDescriptor] = []
            for edge in cancellation.elements(edges()) {
                guard let source = source(of: edge).flatMap({ numbers[$0] }), let destination = destination(of: edge).flatMap({ numbers[$0] })
                else { continue }
                listed.append(edge)
                finder.addEdge(between: source, and: destination, cost: weight.costToExplore(edge, self).distance)
            }
            var chosen: [Int] = []
            var known: Set<Int> = []
            for place in places {
                guard let number = numbers[place] else { return nil }
                if known.insert(number).inserted { chosen.append(number) }
            }
            guard !cancellation.hasRunOut, let result = finder.network(connecting: chosen, using: strategy, cancellation) else { return nil }
            return ConnectingNetwork(
                vertices: Set(chosen.map { vertices[$0] } + result.edges.flatMap { [vertices[finder.ends[$0].0], vertices[finder.ends[$0].1]] }),
                edges: result.edges.map { listed[$0] },
                cost: finder.cost(of: result.edges),
                isOptimal: result.isOptimal
            )
        }
    }
#endif
