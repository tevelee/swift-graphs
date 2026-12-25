import OrderedCollections

/// Union-Find-based algorithm for checking if a graph is cyclic.
public struct UnionFindCyclicProperty<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
    /// The vertices of the checked graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edges of the checked graph.
    public typealias Edge = Graph.EdgeDescriptor

    public struct RootPair {
        public let first: Vertex
        public let second: Vertex

        @usableFromInline init(first: Vertex, second: Vertex) {
            self.first = first
            self.second = second
        }
    }

    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event {
        case edgeExamined(Edge)
        case rootsFound(RootPair)
        case verticesUnioned(RootPair)
        case cycleDetected(Edge)
    }

    public enum EventCases {
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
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
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return false }
        let selection = graph.selectionForTraversal
        let undirected = selection?.isUndirected ?? graph.isUndirected
        guard !cancellation.hasRunOut else { return false }
        let listing = graph.vertices()
        guard !cancellation.hasRunOut else { return false }
        let vertices = OrderedSet(listing)
        guard !cancellation.hasRunOut else { return false }
        var forest = DisjointSetForest(count: vertices.count)
        let edges = selection?.edges() ?? graph.edges()
        guard !cancellation.hasRunOut else { return false }
        var iterator = edges.makeIterator()
        while !cancellation.hasRunOut, let edge = iterator.next() {
            guard !cancellation.hasRunOut else { return false }
            guard let source = graph.source(of: edge), let start = vertices.firstIndex(of: source) else { continue }
            guard !cancellation.hasRunOut else { return false }
            guard let destination = graph.destination(of: edge), let end = vertices.firstIndex(of: destination) else { continue }
            guard !cancellation.hasRunOut else { return false }

            observation?.receive(.edgeExamined(edge))
            guard !cancellation.hasRunOut else { return false }

            let rootSource = forest.root(of: start)
            let rootDestination = forest.root(of: end)
            let roots = RootPair(first: vertices[rootSource], second: vertices[rootDestination])
            observation?.receive(.rootsFound(roots))
            guard !cancellation.hasRunOut else { return false }

            if rootSource == rootDestination {
                // Union-find proves a cycle in the undirected projection. A directed
                // cycle also needs a back edge along the original orientations.
                if undirected || source == destination {
                    observation?.receive(.cycleDetected(edge))
                    return !cancellation.hasRunOut
                }
                // The original vertex sequence may be exhausted. The index keeps its order.
                let closing: (target: Vertex, edge: Edge)?
                if let selection {
                    closing = selection.traversalAfterListing.firstCycleEdge(roots: vertices, firstIncidence: nil)
                } else {
                    closing = graph.firstCycleEdge(roots: vertices, firstIncidence: nil)
                }
                guard let closing else { return false }
                observation?.receive(.cycleDetected(closing.edge))
                return !cancellation.hasRunOut
            }

            forest.joinRoots(rootSource, rootDestination)
            observation?.receive(.verticesUnioned(roots))
        }

        return false
    }
}

extension UnionFindCyclicProperty.Event: EdgeExaminedEvent {
    @inlinable
    public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
        guard case .edgeExamined(let edge) = event else { return nil }
        return edge
    }
}
