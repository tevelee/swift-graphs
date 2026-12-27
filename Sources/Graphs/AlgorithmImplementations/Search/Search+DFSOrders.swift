import DequeModule

extension SearchAlgorithm {
    /// Creates a depth-first search algorithm with a specific order.
    ///
    /// - Parameter order: The DFS order to use for traversal.
    /// - Returns: A DFS ordered search algorithm instance.
    @inlinable
    public static func dfs<Graph>(order: DepthFirstOrder<Graph>) -> Self where Self == OrderedDepthFirstSearch<Graph> {
        .init(order: order)
    }

    /// The same strategy as `dfs(order:)`, spelled out.
    @inlinable
    public static func depthFirst<Graph>(order: DepthFirstOrder<Graph>) -> Self where Self == OrderedDepthFirstSearch<Graph> {
        .init(order: order)
    }
}

/// A lazy depth-first search that emits vertices in the requested order.
/// If a vertex reopens, only its first occurrence in that order is returned.
/// Observers still receive all discoveries and finishes.
public struct OrderedDepthFirstSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The DFS order to use for traversal.
    public let order: DepthFirstOrder<Graph>
    @usableFromInline var base = DepthFirstSearch<Graph>()

    /// Creates a new DFS ordered search algorithm.
    ///
    /// - Parameter order: The DFS order to use for traversal.
    @inlinable
    public init(order: DepthFirstOrder<Graph>) {
        self.order = order
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        var copy = self
        copy.base = base.allowingTraversal(predicate)
        return copy
    }

    /// Performs a depth-first search with specific ordering from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start search from.
    ///   - graph: The graph to search in.
    ///   - observation: An optional observation of the search progress.
    /// - Returns: A sequence of vertices in the specified order.
    @inlinable
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> AnySequence<Graph.VertexDescriptor> {
        AnySequence {
            let cancellation = GraphCancellation(Graph.self)
            guard !cancellation.hasRunOut else { return AnyIterator<Graph.VertexDescriptor> { nil } }
            var pending = Deque<Graph.VertexDescriptor>()
            var iterator = base.orderedIterator(from: source, in: graph, order: order, emit: { pending.append($0) }, observation: observation)
            var emitted: Set<Graph.VertexDescriptor>? = base.reopeningDepth == nil ? nil : []
            var finished = false
            return AnyIterator {
                guard !finished else { return nil }
                while !cancellation.hasRunOut {
                    guard let vertex = pending.popFirst() else {
                        guard iterator.advance() != nil else { break }
                        continue
                    }
                    guard let inserted = emitted?.insert(vertex).inserted else { return vertex }
                    guard !cancellation.hasRunOut else { break }
                    if inserted { return vertex }
                }
                finished = true
                return nil
            }
        }
    }
}

extension OrderedDepthFirstSearch: AlgorithmObserving, StreamingRowStrategy {
    func sharingIncidences() -> Self {
        var copy = self
        copy.base = base.sharingIncidences()
        return copy
    }
}

extension DepthFirstSearch {
    /// Only candidate policies need visit snapshots.
    @inlinable
    func orderedIterator(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        order: DepthFirstOrder<Graph>,
        emit: @escaping (Graph.VertexDescriptor) -> Void,
        observation: AlgorithmObservation<Event>?
    ) -> DepthFirstSearchVisits<Graph>.Iterator {
        var iterator: DepthFirstSearchVisits<Graph>.Iterator
        switch order.mode {
            case .events(let makeObservation):
                let events = makeObservation(graph, emit).followed(by: observation)
                iterator = search(from: source, in: graph, observation: events).makeIterator()
            case .inorder(let read):
                iterator = search(from: source, in: graph, observation: observation).makeIterator()
                let positions = iterator.forest.rows?.sharingPositions(read) ?? read
                iterator.forest.nextInorderEdge = { frame, exhausted in
                    // The boundary between positions exists even when the left
                    // edge never discovers a child. Resume there exactly once.
                    if frame.isFirstVisit {
                        frame.isFirstVisit = false
                        guard !exhausted else {
                            emit(frame.vertex)
                            return nil
                        }
                        let (left, right) = positions(graph, frame.vertex)
                        guard !graph.hasRunOut else { return nil }
                        if let left { observation?.receive(.edgeExamined(left)) }
                        guard !graph.hasRunOut else { return nil }
                        if let right { observation?.receive(.edgeExamined(right)) }
                        guard !graph.hasRunOut else { return nil }
                        frame.examinedEdges = (right.map { [$0] } ?? []).makeIterator()
                        if let left { return left }
                    }
                    guard var remaining = frame.examinedEdges else { return nil }
                    frame.examinedEdges = nil
                    emit(frame.vertex)
                    return exhausted ? nil : remaining.next()
                }
        }
        iterator.recordsResults = shouldTraverse != nil
        return iterator
    }
}
