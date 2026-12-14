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
    func savedPaths<W>(
        from source: VertexDescriptor,
        recording labels: OptimalPredecessors<Self, W>?
    )
        -> ShortestPathsWithAllPredecessors<VertexDescriptor, EdgeDescriptor, W>
    {
        guard var labels, !hasRunOut else {
            return .init(source: source, distances: [:], predecessors: [:], isComplete: false)
        }
        labels.predecessors[source] = nil
        var distances = labels.costs.values.mapValues(Cost.finite)
        for vertex in vertices() where distances[vertex] == nil { distances[vertex] = .infinite }
        return .init(source: source, distances: distances, predecessors: labels.predecessors, isComplete: !hasRunOut)
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Keep membership local to a single branch so zero-cost cycles cannot repeat vertices.
    @usableFromInline
    func predecessorPaths(
        from source: VertexDescriptor,
        to target: VertexDescriptor,
        predecessors: [VertexDescriptor: [EdgeDescriptor]]
    ) -> AnyIterator<Path<VertexDescriptor, EdgeDescriptor>> {
        var arrivals: [(vertex: VertexDescriptor, edge: EdgeDescriptor)] = []
        var active: Set<VertexDescriptor> = [target]
        var stack = [(vertex: target, incoming: (predecessors[target] ?? []).makeIterator())]
        return AnyIterator {
            while !stack.isEmpty, !self.hasRunOut {
                let index = stack.count - 1
                let vertex = stack[index].vertex
                if vertex != source, let edge = stack[index].incoming.next() {
                    if let parent = self.source(of: edge), active.insert(parent).inserted {
                        arrivals.append((vertex, edge))
                        stack.append((parent, (predecessors[parent] ?? []).makeIterator()))
                    }
                    continue
                }
                let path = vertex == source ? Path(from: source, following: arrivals.reversed()) : nil
                active.remove(vertex)
                stack.removeLast()
                _ = arrivals.popLast()
                if let path { return path }
            }
            return nil
        }
    }
}

/// Records equal-cost arrivals during a breadth-first or bounded integer search.
public struct AllPredecessors<Graph: IncidenceGraph, Event>: AllShortestPathsUntilAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Weight = Int
    typealias Vertex = Graph.VertexDescriptor
    let collect: (Graph, Vertex, ((Vertex) -> Bool)?, AlgorithmObservation<Event>?) -> OptimalPredecessors<Graph, Int>?

    /// Enumerates vertex-simple paths to every matching goal on the closest level.
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        guard let labels = collect(graph, source, condition, observation) else { return [] }
        var paths: [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] = []
        for goal in labels.goals {
            if graph.hasRunOut { break }
            paths.append(contentsOf: graph.predecessorPaths(from: source, to: goal, predecessors: labels.predecessors))
        }
        return paths
    }
}

extension AllPredecessors: SingleSourceAllShortestPathsAlgorithm where Graph: VertexListGraph {
    /// Retains every optimal edge without walking the predecessor branches.
    public func shortestPaths(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> ShortestPathsWithAllPredecessors<Graph.VertexDescriptor, Graph.EdgeDescriptor, Int> {
        graph.savedPaths(from: source, recording: collect(graph, source, nil, observation))
    }
}

extension AllPredecessors: ShortestPathSequenceAlgorithm {
    /// Collects the closest level once per iterator.
    public func shortestPathSequence(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph
    ) -> AlgorithmResults<Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>, Event> {
        AlgorithmResults { observation in
            guard let labels = collect(graph, source, { $0 == destination }, observation), !labels.goals.isEmpty else { return AnyIterator { nil } }
            return graph.predecessorPaths(from: source, to: destination, predecessors: labels.predecessors)
        }
    }
}
