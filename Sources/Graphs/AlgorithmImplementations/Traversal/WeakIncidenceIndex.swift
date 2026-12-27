/// Dense positions for traversals that need both directions on an outgoing-only graph.
/// Original descriptors and reverse slot numbers are retained for observers and edge witnesses.
@usableFromInline
struct WeakIncidenceIndex<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
    @usableFromInline typealias Vertex = Graph.VertexDescriptor
    @usableFromInline typealias Edge = Graph.EdgeDescriptor

    /// Index the original edge slots by destination for the reverse pass.
    @usableFromInline struct Incoming {
        @usableFromInline var starts: [Int]
        @usableFromInline var sources: [Int] = []
        @usableFromInline var slots: [Int] = []

        @inlinable
        init?(in graph: Graph, starts outgoing: [Int], targets: [Int], symmetric: Bool, retainingEdges: Bool) {
            starts = Array(repeating: 0, count: outgoing.count)
            // Undirected graphs already supply the reverse incidence at the other endpoint.
            guard !symmetric else { return }
            // The forward row already contains every self-loop.
            for source in outgoing.indices.dropLast() {
                guard !graph.hasRunOut else { return nil }
                for slot in outgoing[source] ..< outgoing[source + 1] where targets[slot] != source {
                    starts[targets[slot] + 1] += 1
                }
            }
            for vertex in outgoing.indices.dropLast() { starts[vertex + 1] += starts[vertex] }
            sources = Array(repeating: 0, count: starts.last ?? 0)
            if retainingEdges { slots = Array(repeating: 0, count: sources.count) }
            var next = starts
            for source in outgoing.indices.dropLast() {
                guard !graph.hasRunOut else { return nil }
                for slot in outgoing[source] ..< outgoing[source + 1] {
                    let target = targets[slot]
                    guard target != source else { continue }
                    if retainingEdges { slots[next[target]] = slot }
                    sources[next[target]] = source
                    next[target] += 1
                }
            }
        }
    }

    @usableFromInline let members: [Vertex]
    /// Where each vertex sits in `members`.
    @usableFromInline let positions: [Vertex: Int]
    @usableFromInline let edges: [Edge]
    @usableFromInline let successorPositions: [Int]
    @usableFromInline let successorStart: [Int]
    @usableFromInline var incoming: Incoming

    // DFS clients have already ruled out symmetry. BFS checks it only
    // after collecting the forward rows, which may be single-pass.
    @inlinable
    init?(_ graph: Graph, symmetric: @autoclosure () -> Bool, retainingEdges: Bool) {
        let cancellation = GraphCancellation(Graph.self)
        guard !cancellation.hasRunOut else { return nil }
        var members: [Vertex] = []
        var positions: [Vertex: Int] = [:]
        for vertex in graph.vertices() {
            // The membership lookup can cancel before insertion hashes the vertex again.
            guard let isNew = cancellation.checkedRead(positions[vertex] == nil) else { return nil }
            guard isNew else { continue }
            positions[vertex] = members.count
            members.append(vertex)
        }

        // The vertex at position `p` has its successors at `successorStart[p] ..< successorStart[p + 1]`.
        // Flat arrays of positions avoid an array and repeated hashing for each vertex.
        var edges: [Edge] = []
        var successorPositions: [Int] = []
        var successorStart = [0]
        for vertex in members {
            guard !cancellation.hasRunOut else { return nil }
            for edge in graph.outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut else { return nil }
                guard let successor = graph.destination(of: edge) else { continue }
                guard !cancellation.hasRunOut, let target = positions[successor] else { return nil }
                if retainingEdges { edges.append(edge) }
                successorPositions.append(target)
            }
            successorStart.append(successorPositions.count)
        }

        guard
            let paired = cancellation.checkedRead(symmetric()),
            let incoming = Incoming(
                in: graph,
                starts: successorStart,
                targets: successorPositions,
                symmetric: paired,
                retainingEdges: retainingEdges
            )
        else { return nil }

        self.members = members
        self.positions = positions
        self.edges = edges
        self.successorPositions = successorPositions
        self.successorStart = successorStart
        self.incoming = incoming
    }
}

@usableFromInline
enum WeakIncidenceSlot {
    case outgoing(Int)
    case incoming(Int)
}

// Follow outgoing edges first, then incoming edges in the original vertex order.
extension WeakIncidenceIndex: IncidenceGraph {
    @usableFromInline typealias VertexDescriptor = Int
    @usableFromInline typealias EdgeDescriptor = (source: Int, destination: Int, edge: WeakIncidenceSlot)

    @inlinable func outgoingEdges(of vertex: Int) -> some Sequence<EdgeDescriptor> {
        let forward = (successorStart[vertex] ..< successorStart[vertex + 1]).lazy.map { slot -> EdgeDescriptor in
            (vertex, successorPositions[slot], .outgoing(slot))
        }
        let backward = (incoming.starts[vertex] ..< incoming.starts[vertex + 1]).lazy.map { slot -> EdgeDescriptor in
            (vertex, incoming.sources[slot], .incoming(slot))
        }
        return JoinedSequences(forward, backward)
    }

    @inlinable func originalEdge(_ slot: WeakIncidenceSlot) -> Edge {
        switch slot {
            case .outgoing(let offset): return edges[offset]
            case .incoming(let offset): return edges[incoming.slots[offset]]
        }
    }

    @inlinable func source(of edge: EdgeDescriptor) -> Int? { edge.source }
    @inlinable func destination(of edge: EdgeDescriptor) -> Int? { edge.destination }
    @inlinable func outDegree(of vertex: Int) -> Int {
        successorStart[vertex + 1] - successorStart[vertex] + incoming.starts[vertex + 1] - incoming.starts[vertex]
    }
}
