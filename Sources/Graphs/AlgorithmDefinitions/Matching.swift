/// A protocol for maximum matching algorithms on bipartite graphs.
public protocol MatchingAlgorithm<Graph>: AlgorithmObserving {
    /// The graph type that this algorithm operates on.
    associatedtype Graph: BipartiteGraph & IncidenceGraph & VertexListGraph where Graph.VertexDescriptor: Hashable
    /// The event type published by the algorithm.
    associatedtype Event

    /// Finds the maximum matching in the bipartite graph.
    ///
    /// - Parameters:
    ///   - graph: The bipartite graph to find matching in
    ///   - observation: An optional algorithm observation
    /// - Returns: The maximum matching result
    func maximumMatching(in graph: Graph, observation: AlgorithmObservation<Event>?) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor>

    /// Writes each pair in both directions and returns the number of pairs.
    func maximumMatching(
        in graph: Graph,
        storingPartnersIn partners: inout some MutablePropertyMap<Graph.VertexDescriptor, Graph.VertexDescriptor?>,
        observation: AlgorithmObservation<Event>?
    ) -> Int
}

/// Result of a maximum matching computation.
public struct MatchingResult<Vertex: Hashable, Edge> {
    /// The maximum matching size (number of matched pairs).
    public let matchingSize: Int

    /// The edges in the maximum matching.
    public let matchingEdges: [Edge]

    /// The vertices that are matched (covered by the matching).
    public let matchedVertices: Set<Vertex>

    /// The vertices that are unmatched (not covered by the matching).
    public let unmatchedVertices: Set<Vertex>

    /// The left partition vertices that are matched.
    public let matchedLeftVertices: Set<Vertex>

    /// The right partition vertices that are matched.
    public let matchedRightVertices: Set<Vertex>

    /// The left partition vertices that are unmatched.
    public let unmatchedLeftVertices: Set<Vertex>

    /// The right partition vertices that are unmatched.
    public let unmatchedRightVertices: Set<Vertex>

    /// Internal mapping from vertex to its matching partner.
    /// This is used to efficiently look up partners without needing graph access.
    @usableFromInline
    let partnerMap: [Vertex: Vertex]

    /// Creates a matching from graph edges, deriving the partitions and partner map.
    ///
    /// The edges may point in either direction. Returns nil if an endpoint cannot be resolved,
    /// two endpoints belong to the same partition or a vertex appears in more than one pair.
    /// This checks the matching's structure. It does not check maximality or optimality.
    public init?<Graph: BipartiteGraph & IncidenceGraph>(matchingEdges: [Edge], in graph: Graph)
    where Graph.VertexDescriptor == Vertex, Graph.EdgeDescriptor == Edge {
        var pairs: [(left: Vertex, right: Vertex, edge: Edge)] = []
        var used = Set<Vertex>()
        for edge in matchingEdges {
            guard let source = graph.source(of: edge), let destination = graph.destination(of: edge),
                let side = graph.partition(of: source), graph.partition(of: destination) == side.opposite,
                used.insert(source).inserted, used.insert(destination).inserted
            else { return nil }
            pairs.append(side == .left ? (source, destination, edge) : (destination, source, edge))
        }
        self.init(pairs: pairs, in: graph)
    }

    /// Creates a matching result from precomputed fields. Prefer `init(matchingEdges:in:)` when the graph is available.
    ///
    /// - Precondition: All fields describe the same matching, and the partner map, when supplied, includes both directions of each pair.
    ///
    /// - Parameters:
    ///   - matchingSize: The maximum matching size
    ///   - matchingEdges: The edges in the maximum matching
    ///   - matchedVertices: The vertices that are matched
    ///   - unmatchedVertices: The vertices that are unmatched
    ///   - matchedLeftVertices: The left partition vertices that are matched
    ///   - matchedRightVertices: The right partition vertices that are matched
    ///   - unmatchedLeftVertices: The left partition vertices that are unmatched
    ///   - unmatchedRightVertices: The right partition vertices that are unmatched
    ///   - partnerMap: Both directions of each pair. With one pair the two matched partitions identify each other.
    ///     With multiple pairs and no map, `partner(of:)` returns nil because a descriptor alone does not identify its endpoints.
    @inlinable
    public init(
        matchingSize: Int,
        matchingEdges: [Edge],
        matchedVertices: Set<Vertex>,
        unmatchedVertices: Set<Vertex>,
        matchedLeftVertices: Set<Vertex>,
        matchedRightVertices: Set<Vertex>,
        unmatchedLeftVertices: Set<Vertex>,
        unmatchedRightVertices: Set<Vertex>,
        partnerMap: [Vertex: Vertex]? = nil
    ) {
        self.matchingSize = matchingSize
        self.matchingEdges = matchingEdges
        self.matchedVertices = matchedVertices
        self.unmatchedVertices = unmatchedVertices
        self.matchedLeftVertices = matchedLeftVertices
        self.matchedRightVertices = matchedRightVertices
        self.unmatchedLeftVertices = unmatchedLeftVertices
        self.unmatchedRightVertices = unmatchedRightVertices

        if let partnerMap {
            self.partnerMap = partnerMap
        } else if matchingSize == 1, let left = matchedLeftVertices.first, let right = matchedRightVertices.first, left != right {
            self.partnerMap = [left: right, right: left]
        } else {
            self.partnerMap = [:]
        }
    }

    /// Check if a vertex is matched.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: True if the vertex is matched
    @inlinable
    public func isMatched(_ vertex: Vertex) -> Bool {
        matchedVertices.contains(vertex)
    }

    /// Check if a vertex is unmatched.
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: True if the vertex is unmatched
    @inlinable
    public func isUnmatched(_ vertex: Vertex) -> Bool {
        unmatchedVertices.contains(vertex)
    }

    /// Get the matching partner of a vertex.
    ///
    /// - Parameter vertex: The vertex to get the partner for
    /// - Returns: The matching partner, or nil if the vertex is unmatched or no partner information was supplied.
    @inlinable
    public func partner(of vertex: Vertex) -> Vertex? {
        guard isMatched(vertex) else { return nil }
        return partnerMap[vertex]
    }
}

extension MatchingResult {
    /// Creates the result of matching the given pairs of left and right vertices.
    @usableFromInline
    init<Graph: BipartiteGraph>(pairs: [(left: Vertex, right: Vertex, edge: Edge)], in graph: Graph)
    where Graph.VertexDescriptor == Vertex, Graph.EdgeDescriptor == Edge {
        var partners: [Vertex: Vertex] = [:]
        for pair in pairs {
            partners[pair.left] = pair.right
            partners[pair.right] = pair.left
        }
        let matched = Set(partners.keys)
        let left = Set(graph.leftPartition())
        let right = Set(graph.rightPartition())
        self.init(
            matchingSize: pairs.count,
            matchingEdges: pairs.map(\.edge),
            matchedVertices: matched,
            unmatchedVertices: left.union(right).subtracting(matched),
            matchedLeftVertices: left.intersection(matched),
            matchedRightVertices: right.intersection(matched),
            unmatchedLeftVertices: left.subtracting(matched),
            unmatchedRightVertices: right.subtracting(matched),
            partnerMap: partners
        )
    }
}

extension MatchingResult: Sendable where Vertex: Sendable, Edge: Sendable {}

extension ObservedAlgorithm: MatchingAlgorithm where Base: MatchingAlgorithm {
    public typealias Graph = Base.Graph

    @inlinable
    public func maximumMatching(
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> MatchingResult<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor> {
        withObservation(observation) { base, combined in base.maximumMatching(in: graph, observation: combined) }
    }

    @inlinable
    public func maximumMatching(
        in graph: Base.Graph,
        storingPartnersIn partners: inout some MutablePropertyMap<Base.Graph.VertexDescriptor, Base.Graph.VertexDescriptor?>,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Int {
        withObservation(observation) { base, combined in base.maximumMatching(in: graph, storingPartnersIn: &partners, observation: combined) }
    }
}

extension BipartiteGraph where Self: IncidenceGraph & VertexListGraph {
    /// Finds the maximum matching using the specified algorithm.
    ///
    /// - Parameters:
    ///   - algorithm: The matching algorithm to use
    /// - Returns: The maximum matching result
    @inlinable
    public func maximumMatching(using algorithm: some MatchingAlgorithm<Self>) -> MatchingResult<VertexDescriptor, EdgeDescriptor> {
        algorithm.maximumMatching(in: self, observation: nil)
    }

    /// Finds a maximum matching and replaces the partner of every graph vertex.
    @inlinable
    public func maximumMatching(
        storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>,
        using algorithm: some MatchingAlgorithm<Self>
    ) -> Int {
        algorithm.maximumMatching(in: self, storingPartnersIn: &partners, observation: nil)
    }
}

// MARK: - Default Implementations

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension BipartiteGraph where Self: IncidenceGraph & VertexListGraph {
        /// Finds the maximum matching using Hopcroft-Karp algorithm as the default.
        /// This is the most efficient algorithm for maximum matching in bipartite graphs.
        ///
        /// - Returns: The maximum matching result
        @inlinable
        public func maximumMatching() -> MatchingResult<VertexDescriptor, EdgeDescriptor> {
            maximumMatching(using: .hopcroftKarp())
        }

        /// Writes partners in both directions using Hopcroft-Karp, with nil for unmatched vertices.
        /// Returns the number of matched pairs.
        @inlinable
        public func maximumMatching(
            storingPartnersIn partners: inout some MutablePropertyMap<VertexDescriptor, VertexDescriptor?>
        ) -> Int {
            maximumMatching(storingPartnersIn: &partners, using: .hopcroftKarp())
        }
    }
#endif

extension MatchingAlgorithm {
    /// Finds a maximum matching without observing algorithm events.
    @inlinable
    public func maximumMatching(in graph: Graph) -> MatchingResult<Graph.VertexDescriptor, Graph.EdgeDescriptor> {
        maximumMatching(in: graph, observation: nil)
    }

    /// Adapts the matching edges from a result-producing algorithm to a partner map.
    @inlinable
    public func maximumMatching(
        in graph: Graph,
        storingPartnersIn partners: inout some MutablePropertyMap<Graph.VertexDescriptor, Graph.VertexDescriptor?>,
        observation: AlgorithmObservation<Event>?
    ) -> Int {
        let result = maximumMatching(in: graph, observation: observation)
        for vertex in graph.vertices() { partners[vertex] = nil }
        for edge in result.matchingEdges {
            if let source = graph.source(of: edge), let destination = graph.destination(of: edge) {
                partners[source] = destination
                partners[destination] = source
            }
        }
        return result.matchingSize
    }
}
