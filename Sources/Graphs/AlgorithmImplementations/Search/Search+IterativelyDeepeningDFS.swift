extension SearchAlgorithm {
    /// Creates an iteratively deepening DFS search algorithm.
    ///
    /// - Parameter maxDepth: The maximum depth to search, or nil for unlimited.
    /// - Returns: An iteratively deepening DFS search algorithm instance.
    @inlinable
    public static func iterativelyDeepeningDFS<Graph>(maxDepth: UInt? = nil) -> Self where Self == IterativelyDeepeningDFSSearch<Graph> {
        .init(maxDepth: maxDepth)
    }
}

/// An iteratively deepening DFS search algorithm implementation for the SearchAlgorithm protocol.
///
/// Each pass increases the depth limit by one if the preceding pass reached a
/// vertex with an unexplored continuation at its limit. A finished vertex can
/// be expanded again through a shorter route within the same pass. Search yields
/// each vertex once; observations include the work of every pass.
///
/// - Complexity: O(b^d) where b is the branching factor and d is the depth
public struct IterativelyDeepeningDFSSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The maximum depth to search, or nil for unlimited.
    public let maxDepth: UInt?
    @usableFromInline
    let shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?

    /// Creates a new iteratively deepening DFS search algorithm.
    ///
    /// - Parameter maxDepth: The maximum depth to search, or nil for unlimited.
    @inlinable
    public init(maxDepth: UInt? = nil) {
        self.maxDepth = maxDepth
        self.shouldTraverse = nil
    }

    @inlinable
    init(maxDepth: UInt?, shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?) {
        self.maxDepth = maxDepth
        self.shouldTraverse = shouldTraverse
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        let earlier = shouldTraverse
        return .init(maxDepth: maxDepth) { candidate in
            (earlier?(candidate) ?? true) && predicate(candidate)
        }
    }

    /// Performs an iteratively deepening DFS search from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start search from.
    ///   - graph: The graph to search in.
    ///   - observation: An optional observation of the search progress.
    /// - Returns: An iteratively deepening DFS search iterator.
    @inlinable
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> IterativelyDeepeningDFSSearchIterator<Graph> {
        IterativelyDeepeningDFSSearchIterator(
            graph: graph,
            source: source,
            observation: observation,
            shouldTraverse: shouldTraverse,
            maxDepth: maxDepth
        )
    }
}

/// An iterator for iteratively deepening DFS search results.
public struct IterativelyDeepeningDFSSearchIterator<Graph: IncidenceGraph>: Sequence where Graph.VertexDescriptor: Hashable {
    public typealias Iterator = IterativelyDeepeningDFSIterator<Graph>
    public typealias Event = DepthFirstSearch<Graph>.Event

    @usableFromInline
    let graph: Graph
    @usableFromInline
    let source: Graph.VertexDescriptor
    @usableFromInline
    let observation: AlgorithmObservation<Event>?
    @usableFromInline
    let shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?
    @usableFromInline
    let maxDepth: UInt?

    @inlinable
    public init(
        graph: Graph,
        source: Graph.VertexDescriptor,
        observation: AlgorithmObservation<Event>? = nil,
        shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?,
        maxDepth: UInt?
    ) {
        self.graph = graph
        self.source = source
        self.observation = observation
        self.shouldTraverse = shouldTraverse
        self.maxDepth = maxDepth
    }

    @inlinable
    public func makeIterator() -> Iterator {
        Iterator(
            graph: graph,
            source: source,
            observation: observation,
            shouldTraverse: shouldTraverse,
            maxDepth: maxDepth
        )
    }
}

extension IterativelyDeepeningDFSSearchIterator: AlgorithmObservationSequence {
    @inlinable
    public func makeIterator(observation: AlgorithmObservation<Event>?) -> Iterator {
        let combined = self.observation.map { $0.followed(by: observation) } ?? observation
        return Iterator(
            graph: graph,
            source: source,
            observation: combined,
            shouldTraverse: shouldTraverse,
            maxDepth: maxDepth
        )
    }
}

/// An iterator that performs iteratively deepening DFS search.
public struct IterativelyDeepeningDFSIterator<Graph: IncidenceGraph>: IteratorProtocol where Graph.VertexDescriptor: Hashable {
    public typealias Element = DepthFirstSearch<Graph>.Result

    @usableFromInline var finished = false
    @usableFromInline var passes: IterativeDeepeningPasses<Graph>
    @usableFromInline var visitedVertices = Set<Graph.VertexDescriptor>()

    @inlinable
    public init(
        graph: Graph,
        source: Graph.VertexDescriptor,
        observation: AlgorithmObservation<DepthFirstSearch<Graph>.Event>? = nil,
        shouldTraverse: ((DepthFirstSearch<Graph>.TraversalCandidate) -> Bool)?,
        maxDepth: UInt?
    ) {
        passes = .init(
            graph: graph,
            source: source,
            observation: observation,
            shouldTraverse: shouldTraverse,
            maxDepth: maxDepth,
            recordsResults: true
        )
    }

    @inlinable
    public mutating func next() -> Element? {
        guard !finished else { return nil }
        while let step = passes.advance() {
            if case .finished(let vertex) = step, visitedVertices.insert(vertex).inserted {
                guard !passes.current.forest.cancellation.hasRunOut else { break }
                return .init(source: passes.current.source, currentVertex: vertex, visits: passes.current.visits)
            }
        }
        finished = true
        return nil
    }
}

@usableFromInline
struct IterativeDeepeningPasses<Graph: IncidenceGraph> where Graph.VertexDescriptor: Hashable {
    @usableFromInline typealias DFS = DepthFirstSearch<Graph>

    @usableFromInline var current: DFS.Iterator
    @usableFromInline var depth: UInt = 0
    @usableFromInline let maxDepth: UInt?

    @inlinable
    init(
        graph: Graph,
        source: Graph.VertexDescriptor,
        observation: AlgorithmObservation<DFS.Event>?,
        shouldTraverse: ((DFS.TraversalCandidate) -> Bool)?,
        maxDepth: UInt?,
        recordsResults: Bool
    ) {
        self.maxDepth = maxDepth
        current = .init(
            graph: graph,
            source: source,
            observation: observation,
            shouldTraverse: shouldTraverse,
            depthBound: .init(0),
            recordsResults: recordsResults
        )
    }

    @inlinable
    mutating func advance() -> DFS.Forest.Step? {
        while true {
            if let step = current.advance() { return step }
            guard !current.forest.cancellation.hasRunOut,
                current.forest.depthBound?.encounteredCutoff == true,
                depth < (maxDepth ?? .max)
            else { return nil }

            depth += 1
            // The completed pass drained the stack and all replay cursors. Keep
            // their storage and the shared input rows, but start a fresh DFS tree.
            current.forest.visits.values.removeAll(keepingCapacity: true)
            current.forest.depthBound?.depths.values.removeAll(keepingCapacity: true)
            current.forest.depthBound?.limit = depth
            current.forest.depthBound?.encounteredCutoff = false
            current.forest.time = 0
            current.visits = .init()
            _ = current.forest.startTree(at: current.source)
        }
    }
}

extension IterativelyDeepeningDFSSearch: AlgorithmObserving {}
