/// Checks for a tree using a rooted search or separate connectivity and cycle algorithms.
public struct CompositeTreePropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph & EdgeListGraph> where Graph.VertexDescriptor: Hashable {
    public struct EdgeCount {
        public let expected: Int
        public let actual: Int

        public init(expected: Int, actual: Int) {
            self.expected = expected
            self.actual = actual
        }
    }

    public enum Event {
        case edgeCountChecked(EdgeCount)
        case edgeCountMismatchDetected(EdgeCount)
        case connectivityCheckStarted
        case connectivityDetermined(Bool)
        case acyclicityCheckStarted
        case acyclicityDetermined(Bool)
    }

    public enum EventCases {
        public static var edgeCountChecked: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountChecked(let value) = $0 else { return nil }
                return value
            }
        }
        public static var edgeCountMismatchDetected: AlgorithmEventCase<Event, EdgeCount> {
            .init {
                guard case .edgeCountMismatchDetected(let value) = $0 else { return nil }
                return value
            }
        }
        public static var connectivityCheckStarted: AlgorithmEventCase<Event, Void> {
            .init {
                guard case .connectivityCheckStarted = $0 else { return nil }
                return ()
            }
        }
        public static var connectivityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .connectivityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
        public static var acyclicityCheckStarted: AlgorithmEventCase<Event, Void> {
            .init {
                guard case .acyclicityCheckStarted = $0 else { return nil }
                return ()
            }
        }
        public static var acyclicityDetermined: AlgorithmEventCase<Event, Bool> {
            .init {
                guard case .acyclicityDetermined(let value) = $0 else { return nil }
                return value
            }
        }
    }

    @usableFromInline
    enum Checks {
        case rooted((Graph, Graph.VertexDescriptor) -> Int)
        case separate(any ConnectedPropertyAlgorithm<Graph>, any CyclicPropertyAlgorithm<Graph>)
    }

    @usableFromInline let checks: Checks

    @inlinable
    init(rooted search: some SearchAlgorithm<Graph>) {
        // Unrestricted DFS and BFS yield each reachable vertex once.
        checks = .rooted { graph, root in
            graph.search(from: root, using: search).reduce(0) { count, _ in count + 1 }
        }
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
            fromRoot: { root, count in isTree(in: graph, from: root, count: count, observation: observation) }
        )
    }

    @inlinable
    func isTree(
        in graph: Graph,
        from root: Graph.VertexDescriptor,
        count: Int,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        observation?.receive(.connectivityCheckStarted)
        guard !graph.hasRunOut else { return false }
        let connected: Bool
        switch checks {
            case .rooted(let reachedCount):
                connected = reachedCount(graph, root) == count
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
