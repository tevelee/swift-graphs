import OrderedCollections

/// Union-Find-based algorithm for checking if a graph is cyclic.
public struct UnionFindCyclicPropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
    public typealias Vertex = Graph.VertexDescriptor
    public typealias Edge = Graph.EdgeDescriptor

    public struct RootPair {
        public let first: Vertex
        public let second: Vertex

        public init(first: Vertex, second: Vertex) {
            self.first = first
            self.second = second
        }
    }

    public enum Event {
        case edgeExamined(Edge)
        case rootsFound(RootPair)
        case verticesUnioned(RootPair)
        case cycleDetected(Edge)
    }

    public enum EventCases {
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .init {
                guard case .edgeExamined(let value) = $0 else { return nil }
                return value
            }
        }
        public static var rootsFound: AlgorithmEventCase<Event, RootPair> {
            .init {
                guard case .rootsFound(let value) = $0 else { return nil }
                return value
            }
        }
        public static var verticesUnioned: AlgorithmEventCase<Event, RootPair> {
            .init {
                guard case .verticesUnioned(let value) = $0 else { return nil }
                return value
            }
        }
        public static var cycleDetected: AlgorithmEventCase<Event, Edge> {
            .init {
                guard case .cycleDetected(let value) = $0 else { return nil }
                return value
            }
        }
    }

    /// Creates a new Union-Find-based cyclic property algorithm.
    @inlinable
    public init() {}

    /// Checks if the graph is cyclic using Union-Find.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is cyclic, `false` otherwise
    @inlinable
    public func isCyclic(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        let vertices = OrderedSet(graph.vertices())
        var forest = DisjointSetForest(count: vertices.count)
        for edge in graph.edges() {
            guard let source = graph.source(of: edge), let start = vertices.firstIndex(of: source),
                let destination = graph.destination(of: edge), let end = vertices.firstIndex(of: destination)
            else { continue }

            observation?.receive(.edgeExamined(edge))

            let rootSource = forest.root(of: start)
            let rootDestination = forest.root(of: end)
            let roots = RootPair(first: vertices[rootSource], second: vertices[rootDestination])
            observation?.receive(.rootsFound(roots))

            if rootSource == rootDestination {
                // Union-find proves a cycle in the undirected projection. A directed
                // cycle also needs a back edge along the original orientations.
                if graph.isUndirected || source == destination {
                    observation?.receive(.cycleDetected(edge))
                    return true
                }
                // The original vertex sequence may be exhausted. The index keeps its order.
                var reported = false
                return DFSCyclicPropertyAlgorithm<Graph>().isCyclic(
                    in: graph,
                    roots: vertices,
                    observation: .init { event in
                        guard !reported, case .backEdgeTraversed(let backEdge) = event else { return }
                        reported = true
                        observation?.receive(.cycleDetected(backEdge))
                    }
                )
            }

            forest.joinRoots(rootSource, rootDestination)
            observation?.receive(.verticesUnioned(roots))
        }

        return false
    }
}

extension UnionFindCyclicPropertyAlgorithm.Event: EdgeExaminedEvent {
    @inlinable
    public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
        guard case .edgeExamined(let edge) = event else { return nil }
        return edge
    }
}
