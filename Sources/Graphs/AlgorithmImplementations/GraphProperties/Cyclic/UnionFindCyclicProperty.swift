/// Union-Find-based algorithm for checking if a graph is cyclic.
public struct UnionFindCyclicProperty<Graph: IncidenceGraph & VertexListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
    /// The vertices of the checked graph.
    public typealias Vertex = Graph.VertexDescriptor
    /// The edges of the checked graph.
    public typealias Edge = Graph.EdgeDescriptor

    /// The vertices that represent the sets of an edge’s endpoints.
    public struct RootPair {
        /// The root of the source’s set.
        public let first: Vertex
        /// The root of the destination’s set.
        public let second: Vertex

        @usableFromInline init(first: Vertex, second: Vertex) {
            self.first = first
            self.second = second
        }
    }

    /// An event emitted while the union-find cycle check runs.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// An edge is about to be checked.
        case edgeExamined(Edge)
        /// The sets that contain the endpoints of the examined edge were looked up. Equal roots mean that the endpoints are already connected.
        case rootsFound(RootPair)
        /// The examined edge joined two separate sets.
        case verticesUnioned(RootPair)
        /// This edge closes a cycle. This is the last event.
        case cycleDetected(Edge)
    }

    /// Selects one kind of event, as in `.observing(.edgeExamined)`.
    public enum EventCases {
        /// Selects examined edges.
        public static var edgeExamined: AlgorithmEventCase<Event, Edge> {
            .edgeExamined
        }
        /// Selects the roots found for each edge.
        public static var rootsFound: AlgorithmEventCase<Event, RootPair> {
            .init {
                guard case .rootsFound(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects the roots of sets as they are joined.
        public static var verticesUnioned: AlgorithmEventCase<Event, RootPair> {
            .init {
                guard case .verticesUnioned(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects the edge that closes a cycle.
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
        let run = Run(graph: graph, observation: observation)
        if let listed = run as? any ListedCycleCheck { return listed.checkEdges() }

        // Supply the edge listing through the same view that shares a partially
        // consumed row with DFS. The original vertex list can be single-pass.
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return false }
        let listing = graph.vertices()
        guard !cancellation.hasRunOut else { return false }
        let vertices = UniqueElements(cancellation.elements(listing))
        guard !cancellation.hasRunOut else { return false }
        return run.check(InducedSubgraph(base: graph, selected: vertices.orderedSet), vertices: vertices)
    }

    @usableFromInline
    struct Run {
        @usableFromInline let graph: Graph
        @usableFromInline let observation: AlgorithmObservation<Event>?

        @inlinable
        init(graph: Graph, observation: AlgorithmObservation<Event>?) {
            self.graph = graph
            self.observation = observation
        }
    }
}

// Dispatch once so a generic caller also keeps the original edge order and
// descriptors, and an independent edge list never needs to buffer rows.
@usableFromInline
protocol ListedCycleCheck {
    func checkEdges() -> Bool
}

extension UnionFindCyclicProperty.Run: ListedCycleCheck where Graph: EdgeListGraph {
    @inlinable func checkEdges() -> Bool { check(graph) }
}

extension UnionFindCyclicProperty.Run {
    @inlinable
    func check<G: IncidenceGraph & VertexListGraph & EdgeListGraph>(
        _ graph: G,
        vertices supplied: UniqueElements<Graph.VertexDescriptor>? = nil
    ) -> Bool where G.VertexDescriptor == Graph.VertexDescriptor, G.EdgeDescriptor == Graph.EdgeDescriptor {
        typealias Check = UnionFindCyclicProperty<Graph>
        let cancellation = GraphCancellation(G.self)
        guard !cancellation.hasRunOut else { return false }
        let selection = graph.selectionForTraversal
        let undirected = selection?.isUndirected ?? graph.isUndirected
        guard !cancellation.hasRunOut else { return false }
        let vertices: UniqueElements<Check.Vertex>
        if let supplied {
            vertices = supplied
        } else {
            let listing = graph.vertices()
            guard !cancellation.hasRunOut else { return false }
            vertices = UniqueElements(listing)
            guard !cancellation.hasRunOut else { return false }
        }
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
            let roots = Check.RootPair(first: vertices[rootSource], second: vertices[rootDestination])
            observation?.receive(.rootsFound(roots))
            guard !cancellation.hasRunOut else { return false }

            if rootSource == rootDestination {
                // Union-find proves a cycle in the undirected projection. A directed
                // cycle also needs a back edge along the original orientations.
                if undirected || start == end {
                    observation?.receive(.cycleDetected(edge))
                    return !cancellation.hasRunOut
                }
                // The original vertex sequence may be exhausted. The index keeps its order.
                let closing: (target: Check.Vertex, edge: Check.Edge, depth: Int)?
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

extension UnionFindCyclicProperty.RootPair: Sendable where Graph.VertexDescriptor: Sendable {}
extension UnionFindCyclicProperty.Event: Sendable where Graph.VertexDescriptor: Sendable, Graph.EdgeDescriptor: Sendable {}

extension UnionFindCyclicProperty.Event: EdgeExaminedEvent {
    @inlinable
    public static func examinedEdge(from event: Self) -> Graph.EdgeDescriptor? {
        guard case .edgeExamined(let edge) = event else { return nil }
        return edge
    }
}
