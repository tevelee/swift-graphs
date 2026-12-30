// EdgeStorage.endpoints(of:) returns nil for a removed edge. Only views that keep
// all the edges and forward both endpoint queries can carry that guarantee.
@usableFromInline
protocol LiveEdgeEndpoints {}

extension StorageBackedAdjacencyList: LiveEdgeEndpoints {}
#if !GRAPHS_USES_TRAITS || GRAPHS_BIPARTITE_GRAPH
    extension StorageBackedBipartiteAdjacencyList: LiveEdgeEndpoints {}
#endif
extension BipartiteGraphView: LiveEdgeEndpoints where Base: LiveEdgeEndpoints {}
extension CancellableGraphView: LiveEdgeEndpoints where Base: LiveEdgeEndpoints {}
extension ComputedEdgePropertyGraph: LiveEdgeEndpoints where Base: LiveEdgeEndpoints {}
extension ComputedVertexPropertyGraph: LiveEdgeEndpoints where Base: LiveEdgeEndpoints {}
extension ReversedGraphView: LiveEdgeEndpoints where Base: LiveEdgeEndpoints {}

extension GraphPath where Vertex: Hashable, Edge: Equatable {
    /// Checks that every vertex is listed and each saved edge still joins the recorded vertices in traversal order.
    ///
    /// Repeated vertices and edges are allowed. A path with no edges needs only its starting vertex.
    /// The check uses descriptor equality and makes no claim about cost or optimality.
    /// - Throws: `VerificationError.invalidPath` for a missing vertex or invalid step.
    /// - Complexity: O(V + P + D) expected time for P steps and constant-time endpoint lookups.
    ///   D is zero for storage-backed adjacency lists and views that preserve their endpoint lookups.
    ///   For other graphs with hashable edges, D counts outgoing incidences once per distinct source.
    ///   Otherwise D counts them once per visit to their source. Each row is opened at most once.
    ///   Uses O(P + 1) extra space. When a storage-backed list supplies a `UniqueElements`
    ///   vertex listing with constant-time lookup, verification takes O(P + 1) expected
    ///   time and O(1) extra space, excluding the cost of obtaining the listing.
    @inlinable
    public func verify<G: IncidenceGraph<Vertex, Edge> & VertexListGraph>(in graph: G) throws {
        let cancellation = GraphCancellation(G.self)
        try cancellation.checking {
            guard vertices.count == edges.count + 1, vertices.first == source else { throw VerificationError.invalidPath }
            try cancellation.check()
            guard vertices.last == destination else { throw VerificationError.invalidPath }
            try cancellation.check()
            let listing = graph.vertices()
            try cancellation.check()
            let stored = graph is any LiveEdgeEndpoints

            // Validate membership in a single pass and report whether any vertex repeats.
            func verifyByScanning() throws -> Bool {
                var missing: Set<Vertex> = []
                for vertex in vertices {
                    try cancellation.check()
                    missing.insert(vertex)
                }
                try cancellation.check()
                let hasRepeats = missing.count < vertices.count
                for vertex in cancellation.elements(listing) {
                    missing.remove(vertex)
                    if missing.isEmpty { break }
                }
                try cancellation.check()
                guard missing.isEmpty else { throw VerificationError.invalidPath }
                return hasRepeats
            }

            let groupDepartures: Bool
            // A stored path needs no grouping by source. Reuse an existing index
            // when the listing can answer each membership query in constant time.
            if stored, let index = listing as? UniqueElements<Vertex>, index.hasConstantTimeLookup {
                for vertex in vertices {
                    guard index.contains(vertex) else { throw VerificationError.invalidPath }
                    try cancellation.check()
                }
                groupDepartures = false
            } else {
                groupDepartures = try verifyByScanning()
            }

            func check(_ edge: Edge, at index: Int) throws {
                try cancellation.check()
                let start = graph.source(of: edge)
                try cancellation.check()
                guard start == vertices[index] else { throw VerificationError.invalidPath }
                try cancellation.check()
                let end = graph.destination(of: edge)
                try cancellation.check()
                guard end == vertices[index + 1] else { throw VerificationError.invalidPath }
            }

            // Ask the view itself so reversals and cancellation still apply.
            if stored {
                for index in edges.indices { try check(edges[index], at: index) }
                return
            }

            // A simple path never needs to group steps by source.
            if !groupDepartures {
                for index in edges.indices {
                    try cancellation.check()
                    let row = graph.outgoingEdges(of: vertices[index])
                    guard let edge = cancellation.elements(row).first(where: { edges[index] == $0 }) else {
                        throw VerificationError.invalidPath
                    }
                    try check(edge, at: index)
                }
                return
            }

            // On repeated departures, one live descriptor can witness several steps.
            // Those steps must agree on their destination, even if the path was built by hand.
            func checkDepartures<Key: Hashable>(_: Key.Type, from vertex: Vertex, steps: [Int]) throws {
                var required: [Key: Int] = [:]
                for step in steps {
                    try cancellation.check()
                    guard let key = edges[step] as? Key else { throw VerificationError.invalidPath }
                    if let previous = required.updateValue(step, forKey: key) {
                        try cancellation.check()
                        guard vertices[previous + 1] == vertices[step + 1] else { throw VerificationError.invalidPath }
                    }
                }
                try cancellation.check()
                for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                    guard let key = edge as? Key else { throw VerificationError.invalidPath }
                    guard let step = required.removeValue(forKey: key) else { continue }
                    try check(edge, at: step)
                    if required.isEmpty { return }
                }
                throw VerificationError.invalidPath
            }

            // Other graphs may read endpoints straight from an absent descriptor.
            // Match live incidences against all visits to their source in a single pass.
            var visits: [Vertex: [Int]] = [:]
            for index in edges.indices {
                try cancellation.check()
                visits[vertices[index], default: []].append(index)
            }
            for index in edges.indices {
                try cancellation.check()
                let vertex = vertices[index]
                guard var pending = visits.removeValue(forKey: vertex) else { continue }
                try cancellation.check()
                if pending.count > 1, let type = Edge.self as? any Hashable.Type {
                    try checkDepartures(type, from: vertex, steps: pending)
                    continue
                }
                for edge in cancellation.elements(graph.outgoingEdges(of: vertex)) {
                    try pending.removeAll { step in
                        try cancellation.check()
                        guard edges[step] == edge else { return false }
                        try check(edge, at: step)
                        return true
                    }
                    if pending.isEmpty { break }
                }
                guard pending.isEmpty else { throw VerificationError.invalidPath }
            }
        }
    }
}
