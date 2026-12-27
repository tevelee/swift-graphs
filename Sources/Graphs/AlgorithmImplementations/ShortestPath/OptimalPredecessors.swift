/// Tentative labels and optimal edges shared by full-source and goal-directed searches.
@usableFromInline
struct OptimalPredecessors<G: IncidenceGraph, Weight: AdditiveArithmetic & Comparable> where G.VertexDescriptor: Hashable {
    @usableFromInline typealias Vertex = G.VertexDescriptor
    @usableFromInline typealias Edge = G.EdgeDescriptor
    @usableFromInline var costs = SparsePropertyMap<Vertex, Weight>()
    @usableFromInline var predecessors: [Vertex: [Edge]] = [:]
    @usableFromInline var goals: [Vertex] = []

    @inlinable init(source: Vertex) {
        costs[source] = .zero
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Only a completed search can certify every tie, especially across zero-cost edges.
    @inlinable
    func savedPaths<W>(
        from source: VertexDescriptor,
        sharing shared: SearchRows<Self>?,
        recording collect: (SearchRows<Self>?) -> OptimalPredecessors<Self, W>?
    ) -> ShortestPathsWithAllPredecessors<VertexDescriptor, EdgeDescriptor, W> {
        typealias Result = ShortestPathsWithAllPredecessors<VertexDescriptor, EdgeDescriptor, W>
        let cancellation = GraphCancellation(Self.self)
        let incomplete = Result(source: source, distances: [:], predecessors: [:], isComplete: false)
        // Shared searches already own their input. Only standalone results
        // with hashable edges can be queried as predecessor subgraphs.
        let savesInput = shared == nil && EdgeDescriptor.self is any Hashable.Type
        let replay = savesInput && SearchRows<Self>.needsReplay
        let rows = replay ? SearchRows.saving(self) : nil
        guard var labels = collect(shared ?? rows), !cancellation.hasRunOut else { return incomplete }
        labels.predecessors[source] = nil
        let listing = savesInput ? cancellation.collected(vertices()) : shared?.vertices
        guard !cancellation.hasRunOut else { return incomplete }
        let finite = labels.costs.values
        var distances: [VertexDescriptor: Cost<W>]
        var outgoing: [VertexDescriptor: [EdgeDescriptor]] = [:]
        // A full row can reuse the search's hash table. A source outside the
        // listing can make the counts match even when a listed vertex is missing.
        if rows == nil, !cancellation.enabled, let listing, finite.count >= listing.count,
            listing.allSatisfy({ finite[$0] != nil })
        {
            distances = finite.mapValues(Cost.finite)
        } else {
            distances = infiniteDistances(listing: listing, as: W.self)
            for (vertex, cost) in finite {
                guard !cancellation.hasRunOut else { return incomplete }
                distances[vertex] = .finite(cost)
                // A completed full-source search expanded every finite label.
                if let rows {
                    guard let row = cancellation.checkedRead(rows.prefix(self, vertex).values) else { return incomplete }
                    outgoing[vertex] = row
                }
            }
        }
        var result = Result(source: source, distances: distances, predecessors: labels.predecessors)
        if savesInput { result.listing = listing }
        if rows != nil { result.outgoing = outgoing }
        if let read = rows?.incoming {
            // Only ties can put discovery order at odds with incoming order.
            // A unique winner already gives the entire visible incoming row.
            var incoming = labels.predecessors
            for (vertex, winners) in cancellation.elements(labels.predecessors) where winners.count > 1 {
                guard let row = cancellation.checkedRead(read(vertex, winners)) else { return incomplete }
                incoming[vertex] = row
            }
            result.incoming = incoming
        }
        // Only a different listing order needs a separate copy of the edges.
        if let listing, let original = rows?.listing {
            var originalRows: [VertexDescriptor: [EdgeDescriptor]] = [:]
            for vertex in cancellation.elements(listing) where finite[vertex] != nil {
                let row = cancellation.collected(original(vertex))
                guard !cancellation.hasRunOut else { return incomplete }
                originalRows[vertex] = row
            }
            result.selectedIncidences = originalRows
        }
        return cancellation.hasRunOut ? incomplete : result
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Keep membership local to a single branch so zero-cost cycles cannot repeat vertices.
    @inlinable
    func predecessorPaths(
        from source: VertexDescriptor,
        to target: VertexDescriptor,
        predecessors: [VertexDescriptor: [EdgeDescriptor]]
    ) -> PredecessorPaths<Self> {
        PredecessorPaths(graph: self, source: source, target: target, predecessors: predecessors)
    }
}

/// Backtracks in place. Eager callers can drain the same stack without
/// allocating a closure or dynamically dispatching each step.
@usableFromInline
struct PredecessorPaths<G: IncidenceGraph>: IteratorProtocol, Sequence where G.VertexDescriptor: Hashable {
    @usableFromInline typealias Vertex = G.VertexDescriptor
    @usableFromInline typealias Edge = G.EdgeDescriptor
    @usableFromInline let graph: G
    @usableFromInline let cancellation = GraphCancellation(G.self)
    @usableFromInline let source: Vertex
    @usableFromInline let predecessors: [Vertex: [Edge]]
    @usableFromInline var arrivals: [(vertex: Vertex, edge: Edge)] = []
    @usableFromInline var active: Set<Vertex>
    @usableFromInline var stack: [(vertex: Vertex, incoming: IndexingIterator<[Edge]>)]

    @inlinable
    init(graph: G, source: Vertex, target: Vertex, predecessors: [Vertex: [Edge]]) {
        self.graph = graph
        self.source = source
        self.predecessors = predecessors
        // Every route includes the source. Keep it in the set across branches
        // instead of inserting and removing it for every completed path.
        active = []
        stack = []
        guard !cancellation.hasRunOut else { return }
        active.reserveCapacity(2)
        active.insert(source)
        guard !cancellation.hasRunOut else { return }
        active.insert(target)
        guard !cancellation.hasRunOut else { return }
        stack = [(target, (predecessors[target] ?? []).makeIterator())]
    }

    @inlinable
    mutating func next() -> GraphPath<Vertex, Edge>? {
        while !stack.isEmpty, !cancellation.hasRunOut {
            let index = stack.count - 1
            let vertex = stack[index].vertex
            let atRoot = vertex == source
            guard !cancellation.hasRunOut else { break }
            if !atRoot, let edge = stack[index].incoming.next() {
                guard let parent = graph.predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation) else { continue }
                let atSource = parent == source
                guard !cancellation.hasRunOut, atSource || active.insert(parent).inserted, !cancellation.hasRunOut else { continue }
                let incoming = atSource ? [] : predecessors[parent] ?? []
                arrivals.append((vertex, edge))
                stack.append((parent, incoming.makeIterator()))
                continue
            }
            let path = atRoot ? GraphPath(from: source, following: arrivals.reversed()) : nil
            if !atRoot { active.remove(vertex) }
            stack.removeLast()
            _ = arrivals.popLast()
            if let path { return path }
        }
        // Discard any remaining alternatives if cancellation interrupted backtracking.
        stack.removeAll()
        return nil
    }
}

/// Records equal-cost arrivals during a breadth-first or bounded integer search.
public struct AllPredecessors<Graph: IncidenceGraph, Event>: AllShortestPathsUntilAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Weight = Int
    @usableFromInline typealias Vertex = Graph.VertexDescriptor
    @usableFromInline var rows: SearchRows<Graph>?
    @usableFromInline let collect: (Graph, SearchRows<Graph>?, Vertex, ((Vertex) -> Bool)?, AlgorithmObservation<Event>?) -> OptimalPredecessors<Graph, Int>?

    @inlinable
    init(
        collect: @escaping (Graph, SearchRows<Graph>?, Vertex, ((Vertex) -> Bool)?, AlgorithmObservation<Event>?) -> OptimalPredecessors<Graph, Int>?
    ) {
        self.collect = collect
    }

    /// Enumerates vertex-simple paths to every matching goal on the closest level.
    @inlinable public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        guard let labels = collect(graph, nil, source, condition, observation) else { return [] }
        var paths: [GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>] = []
        for goal in labels.goals {
            if graph.hasRunOut { break }
            paths.append(contentsOf: graph.predecessorPaths(from: source, to: goal, predecessors: labels.predecessors))
        }
        return graph.hasRunOut ? [] : paths
    }
}

extension AllPredecessors: ReplayingRowStrategy {}

extension AllPredecessors: SingleSourceAllShortestPathsAlgorithm where Graph: VertexListGraph {
    /// Retains every optimal edge without walking the predecessor branches.
    @inlinable
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ShortestPathsWithAllPredecessors<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int> {
        graph.savedPaths(from: source, sharing: rows) { input in
            collect(graph, input, source, nil, observation)
        }
    }
}

extension AllPredecessors: ShortestPathSequenceAlgorithm {
    /// Collects the closest level once per iterator.
    @inlinable public func shortestPathSequence(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> AlgorithmResults<GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Event> {
        AlgorithmResults { observation in
            guard let labels = collect(graph, nil, source, { $0 == destination }, observation), !labels.goals.isEmpty else { return AnyIterator { nil } }
            var paths = graph.predecessorPaths(from: source, to: destination, predecessors: labels.predecessors)
            return AnyIterator { paths.next() }
        }
    }
}
