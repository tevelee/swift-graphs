/// The incoming edges of the best labels seen so far, including distinct parallel edges.
@usableFromInline
struct OptimalPredecessors<G: IncidenceGraph> where G.VertexDescriptor: Hashable {
    @usableFromInline typealias Vertex = G.VertexDescriptor
    @usableFromInline typealias Edge = G.EdgeDescriptor
    @usableFromInline var predecessors: [Vertex: [(vertex: Vertex, edge: Edge)]] = [:]
    @usableFromInline init() {}

    @inlinable mutating func record(from vertex: Vertex, to next: Vertex, via edge: Edge, replacing: Bool = false) {
        if replacing {
            predecessors[next] = [(vertex, edge)]
        } else {
            predecessors[next, default: []].append((vertex, edge))
        }
    }

    /// Walks the predecessor branches with one mutable path. Keeping membership on the
    /// current branch permits distinct paths through a zero-weight cycle without revisiting a vertex.
    @inlinable
    func enumeratePaths(
        from source: Vertex,
        to target: Vertex,
        in graph: G,
        emit: (Path<Vertex, Edge>) -> Void
    ) {
        var arrivals: [(vertex: Vertex, edge: Edge)] = []
        var active: Set<Vertex> = [target]
        var stack = [(vertex: target, incoming: (predecessors[target] ?? []).makeIterator())]
        while !stack.isEmpty, !graph.hasRunOut {
            let index = stack.count - 1
            let vertex = stack[index].vertex
            if vertex == source {
                emit(Path(from: source, following: arrivals.reversed()))
            } else if let predecessor = stack[index].incoming.next() {
                if active.insert(predecessor.vertex).inserted {
                    arrivals.append((vertex, predecessor.edge))
                    stack.append((predecessor.vertex, (predecessors[predecessor.vertex] ?? []).makeIterator()))
                }
                continue
            }
            stack.removeLast()
            active.remove(vertex)
            _ = arrivals.popLast()
        }
    }
}

/// Records equal-cost arrivals during a breadth-first or bounded integer search.
public struct AllPredecessors<Graph: IncidenceGraph, Event>: AllShortestPathsUntilAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Weight = Int
    typealias Vertex = Graph.VertexDescriptor
    let collect: (Graph, Vertex, (Vertex) -> Bool, AlgorithmObservation<Event>?, inout OptimalPredecessors<Graph>) -> [Vertex]

    /// Enumerates vertex-simple paths to every matching goal on the closest level.
    public func allShortestPaths(
        from source: Graph.VertexDescriptor,
        until condition: @escaping (Graph.VertexDescriptor) -> Bool,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] {
        var predecessors = OptimalPredecessors<Graph>()
        let goals = collect(graph, source, condition, observation, &predecessors)
        var paths: [Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>] = []
        for goal in goals {
            if graph.hasRunOut { break }
            predecessors.enumeratePaths(from: source, to: goal, in: graph) { paths.append($0) }
        }
        return paths
    }
}
