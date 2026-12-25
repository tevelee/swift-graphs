#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Bron-Kerbosch algorithm for finding all maximal cliques.
    ///
    /// This algorithm finds all maximal cliques using the Bron-Kerbosch algorithm
    /// with pivoting for improved performance. An edge joins its two ends whichever way it points, so on a
    /// directed graph the cliques are those of its underlying undirected graph.
    /// Self-loops and parallel edges do not affect clique membership.
    ///
    /// - Complexity: O(3^(n/3)) in worst case, but typically much faster in practice
    public struct BronKerboschCliqueDetection<Graph: IncidenceGraph & VertexListGraph>: MaximalCliqueSequenceAlgorithm
    where Graph.VertexDescriptor: Hashable {
        @usableFromInline var reciprocal = false

        /// Requires a connection in both directions for every distinct pair of members.
        @inlinable
        public func requiringReciprocalEdges() -> Self {
            var copy = self
            copy.reciprocal = true
            return copy
        }

        @usableFromInline var lowerBound = 0
        @usableFromInline var required: Set<Graph.VertexDescriptor> = []

        /// Prunes branches that cannot reach this many vertices. The largest requested bound wins.
        @inlinable
        public func minimumSize(_ size: Int) -> Self {
            precondition(size >= 0)
            var copy = self
            copy.lowerBound = max(lowerBound, size)
            return copy
        }

        /// Requires this vertex as well as every previously required vertex.
        /// Missing or mutually nonadjacent vertices yield no cliques.
        @inlinable
        public func containing(_ vertex: Graph.VertexDescriptor) -> Self {
            var copy = self
            copy.required.insert(vertex)
            return copy
        }

        /// Creates a new Bron-Kerbosch clique detection algorithm.
        @inlinable
        public init() {}

        @inlinable
        public func findCliques(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CliqueDetectionResult<Graph.VertexDescriptor> {
            let results = Array(cliques(in: graph, observation: observation))
            return CliqueDetectionResult(cliques: graph.hasRunOut ? [] : results)
        }

        /// Resumes the configured search after each maximal clique.
        @inlinable
        public func maximalCliques(in graph: Graph) -> AlgorithmResults<[Graph.VertexDescriptor], Event> {
            AlgorithmResults { cliques(in: graph, observation: $0) }
        }

        @inlinable
        func cliques(in graph: Graph, observation: AlgorithmObservation<Event>?) -> AnyIterator<[Graph.VertexDescriptor]> {
            BronKerboschCliqueDetectionRun(on: graph).cliqueIterator(
                minimumSize: lowerBound,
                required: required,
                reciprocal: reciprocal,
                observation: observation
            )
        }
    }

    extension BronKerboschCliqueDetection: Sendable where Graph.VertexDescriptor: Sendable {}

    extension CliqueDetectionAlgorithm {
        /// Creates a Bron-Kerbosch clique detection algorithm.
        ///
        /// - Returns: A new Bron-Kerbosch algorithm
        @inlinable
        public static func bronKerbosch<Graph: IncidenceGraph & VertexListGraph>() -> Self
        where Self == BronKerboschCliqueDetection<Graph>, Graph.VertexDescriptor: Hashable {
            .init()
        }
    }
#endif
