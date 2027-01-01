/// Checks for a tree using a rooted search or separate connectivity and cycle algorithms.
public struct CompositeTreeProperty<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
    /// The number of edges that a tree with these vertices has, and the number that the graph has.
    public struct EdgeCount {
        /// One edge less than there are vertices.
        public let expected: Int
        /// The number of edges in the graph.
        public let actual: Int

        @usableFromInline init(expected: Int, actual: Int) {
            self.expected = expected
            self.actual = actual
        }
    }

    /// An event emitted while the separate checks for a tree run.
    #if hasAttribute(nonexhaustive)
        @nonexhaustive
    #endif
    public enum Event: HasEventCases {
        /// The named selectors for this event stream.
        public typealias Cases = EventCases

        /// The number of edges was compared with the number that a tree needs.
        case edgeCountChecked(EdgeCount)
        /// The number of edges rules out a tree. This is the last event.
        case edgeCountMismatchDetected(EdgeCount)
        /// The check for connected vertices started.
        case connectivityCheckStarted
        /// The check for connected vertices finished. False means that the graph is not a tree.
        case connectivityDetermined(Bool)
        /// The check for cycles started.
        case acyclicityCheckStarted
        /// The check for cycles finished. True means that the graph has none.
        case acyclicityDetermined(Bool)
    }

    /// Selects one kind of event for `.observing`, such as `EventCases.edgeCountChecked`.
    public enum EventCases {
        /// Selects the comparison of edge counts.
        public static var edgeCountChecked: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountChecked(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects an edge count that rules out a tree.
        public static var edgeCountMismatchDetected: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountMismatchDetected(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects the start of the connectivity check.
        public static var connectivityCheckStarted: AlgorithmEventCase<Event, Void> {
            .init {
                guard case .connectivityCheckStarted = $0 else { return nil }
                return ()
            }
        }
        /// Selects the result of the connectivity check.
        public static var connectivityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .connectivityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
        /// Selects the start of the cycle check.
        public static var acyclicityCheckStarted: AlgorithmEventCase<Event, Void> {
            .init {
                guard case .acyclicityCheckStarted = $0 else { return nil }
                return ()
            }
        }
        /// Selects the result of the cycle check.
        public static var acyclicityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .acyclicityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
    }

    @usableFromInline
    enum RootedSearch {
        case dfs, bfs

        @inlinable
        func reachesAll<G: IncidenceGraph>(
            _ vertices: TreeVertices<G.VertexDescriptor>,
            in graph: G,
            from root: G.VertexDescriptor
        ) -> Bool where G.VertexDescriptor: Hashable {
            // Each search yields every reachable vertex once.
            switch self {
                case .dfs:
                    let visits = graph.search(from: root, using: vertices.restricting(DepthFirstSearch<G>()))
                    return visits.reduce(0) { count, _ in count + 1 } == vertices.count
                case .bfs:
                    let visits = graph.search(from: root, using: vertices.restricting(BreadthFirstSearch<G>()))
                    return visits.reduce(0) { count, _ in count + 1 } == vertices.count
            }
        }
    }

    @usableFromInline
    enum Checks {
        case rooted(RootedSearch)
        case separate(any ConnectedPropertyAlgorithm<Graph>, any CyclicPropertyAlgorithm<Graph>)
    }

    @usableFromInline let checks: Checks

    @inlinable
    init(rooted search: RootedSearch) {
        checks = .rooted(search)
    }

    /// Creates a new composite tree property algorithm.
    ///
    /// - Parameters:
    ///   - connectedAlgorithm: The connected property algorithm to use
    ///   - cyclicAlgorithm: The cyclic property algorithm to use
    @inlinable
    public init(
        connectedAlgorithm: any ConnectedPropertyAlgorithm<Graph>,
        cyclicAlgorithm: any CyclicPropertyAlgorithm<Graph>
    ) {
        checks = .separate(connectedAlgorithm, cyclicAlgorithm)
    }

    /// Checks if the graph is a tree using composite algorithms.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is a tree, `false` otherwise
    @inlinable
    public func isTree(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        graph.checkTree(
            observing: observation != nil,
            checked: { observation?.receive(.edgeCountChecked(.init(expected: $0, actual: $1))) },
            mismatch: { observation?.receive(.edgeCountMismatchDetected(.init(expected: $0, actual: $1))) },
            fromRoot: { root, vertices, selection in
                isTree(in: graph, selection: selection, from: root, vertices: vertices, observation: observation)
            }
        )
    }

    @inlinable
    func isTree(
        in graph: Graph,
        selection: MemoizedGraph<Graph>?,
        from root: Graph.VertexDescriptor,
        vertices: TreeVertices<Graph.VertexDescriptor>,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        observation?.receive(.connectivityCheckStarted)
        guard !graph.hasRunOut else { return false }
        let connected: Bool
        switch checks {
            case .rooted(let search):
                connected =
                    selection.map { search.reachesAll(vertices, in: $0, from: root) }
                    ?? search.reachesAll(vertices, in: graph, from: root)
            case .separate(let connectivity, _):
                connected = graph.isConnected(using: connectivity)
        }
        guard !graph.hasRunOut else { return false }
        observation?.receive(.connectivityDetermined(connected))
        guard connected, !graph.hasRunOut else { return false }

        observation?.receive(.acyclicityCheckStarted)
        guard !graph.hasRunOut else { return false }
        // Reaching V vertices already uses V - 1 distinct tree edges. No edge
        // remains to close a cycle. Explicit strategies still own their decisions.
        let acyclic: Bool
        switch checks {
            case .rooted:
                acyclic = true
            case .separate(_, let cycle):
                acyclic = !graph.isCyclic(using: cycle)
        }
        guard !graph.hasRunOut else { return false }
        observation?.receive(.acyclicityDetermined(acyclic))
        return !graph.hasRunOut && acyclic
    }
}

extension CompositeTreeProperty.EdgeCount: Sendable {}
extension CompositeTreeProperty.Event: Sendable {}
